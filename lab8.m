%% ПАРАМЕТРЫ И СООБЩЕНИЕ
alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
str = 'Hello Sibsutis Hello Sibsutis Hello Sibsutis Hello Subs';

% Параметры системы (как в вашем примере)
Tcp_ratio = 1/8;
RS = 9;             % Шаг пилотов
BW = 13e6;          % Полоса пропускания
f_carrier = 1.7e9;  % Несущая частота
Ts = 1/BW;
N_b = 8;            % Количество лучей
N0_dB = -20;       % Мощность шума для wgn (дБВт)

fprintf('Входная строка: %s\n', str);

%% КОДИРОВАНИЕ И МОДУЛЯЦИЯ

% 1. Бинарное представление
bits = [];
for j = 1:length(str)
    bin_str = dec2bin(double(str(j)), 8);
    current_bits = bin_str - '0';
    bits = [bits, current_bits];
end

% 2. Сверточное кодирование
trellis = poly2trellis(7, [171 133]);
coded = convenc(bits, trellis);

% 3. Перемежение
[interleaved, perm] = interleaver(coded);

% 4. QPSK Модуляция
c = [];
for i = 1:2:length(interleaved)
    if i+1 > length(interleaved), break; end
    sym = (1/sqrt(2))*((1-2*interleaved(i)) + 1j*(1-2*interleaved(i+1)));
    c = [c sym];
end
Nqpsk = length(c);

% 5. OFDM Модуляция (Ваша логика размещения)
NRS = floor(Nqpsk/(RS-1)) + 1; 
rs_sc = 1:(RS+1):(Nqpsk+NRS);
if rs_sc(end) > (Nqpsk+NRS), rs_sc(end) = []; end

opor_sig = ones(1, length(rs_sc));
N_active_total = Nqpsk + length(rs_sc);

Mux = zeros(1, N_active_total);
data_sc = setdiff(1:N_active_total, rs_sc);

% Заполняем данные строго по индексам
if length(data_sc) >= Nqpsk
    Mux(data_sc(1:Nqpsk)) = c; 
else
    error('Ошибка размеров кадра');
end
Mux(rs_sc) = opor_sig; 

C_guard = 1/4;
Nz = round(C_guard * N_active_total);
half = floor(N_active_total/2);

% Формирование спектра с DC нулем
ofdm_spectrum_full = [zeros(1,Nz), Mux(1:half), 0, Mux(half+1:end), zeros(1,Nz)];

ofdm_symb = ifft(ofdm_spectrum_full);

cp_size = floor(length(ofdm_symb)/8);
Stx = [ofdm_symb(end-cp_size+1:end), ofdm_symb];

%% КАНАЛ (С нормировкой мощности для корректного SNR)

% Нормируем сигнал к единичной мощности перед каналом
Stx = Stx / sqrt(mean(abs(Stx).^2));

D = 10 + (500-10)*rand(1, N_b);
min_D = min(D);
tau = zeros(1, N_b);
G = zeros(1, N_b);

for i=1:N_b
    tau(i) = round((D(i)-min_D)/(3e8*Ts));
    G(i) = (1/D(i)) * exp(-1j*2*pi*f_carrier*D(i)/3e8); 
end

L = length(Stx);
S = zeros(N_b, L + max(tau));

for i=1:N_b
    for k=1:(L + tau(i))
        if k > tau(i)
            S(i,k) = Stx(k - tau(i));
        end
    end
end

Smpy = sum(S .* G.', 1);
Smpy = Smpy / sqrt(mean(abs(Smpy).^2)); % Нормируем многолучевой сигнал

% Шум через wgn
n = wgn(1, length(Smpy), N0_dB, 'complex');
Srx = Smpy + n;
Srx = Srx(1:L);

%% ДЕМОДУЛЯЦИЯ

rx_no_cp = Srx(cp_size+1:end);
out = fft(rx_no_cp);

% Извлечение активного спектра (обратное преобразование структуры Tx)
informSpectrum_raw = out(Nz+1 : end-Nz);
mid_idx = half + 1;
% Удаляем центральный DC ноль
informSpectrum = [informSpectrum_raw(1:mid_idx-1), informSpectrum_raw(mid_idx+1:end)];

% Оценка канала
valid_pilots = rs_sc <= length(informSpectrum);
rs_sc_valid = rs_sc(valid_pilots);
opor_sig_valid = opor_sig(valid_pilots);

hw = informSpectrum(rs_sc_valid) ./ opor_sig_valid;
EQ = interp1(rs_sc_valid, hw, 1:length(informSpectrum), 'linear', 'extrap');

informSpectrumEQ = informSpectrum ./ EQ;

% Извлечение данных
data_sc_valid = data_sc(1:Nqpsk);
modSymbRx = informSpectrumEQ(data_sc_valid);

%% ДЕКОДИРОВАНИЕ

bits_rx = zeros(1, length(modSymbRx)*2);
for i = 1:length(modSymbRx)
    bits_rx(2*i-1) = real(modSymbRx(i)) < 0;
    bits_rx(2*i) = imag(modSymbRx(i)) < 0;
end

bits_deint = deinterleaver(bits_rx, perm);
decoded = vitdec(bits_deint, trellis, length(bits), 'trunc', 'hard');

%% РЕЗУЛЬТАТЫ

num_bytes = length(decoded) / 8;
decoded_str = '';
for i = 1:num_bytes
    start_idx = (i - 1) * 8 + 1;
    end_idx = i * 8;
    decoded_b = decoded(start_idx:end_idx);
    byte_bits_str = num2str(decoded_b); 
    byte_bits_str(byte_bits_str == ' ') = '';
    dec_val = bin2dec(byte_bits_str);
    char_val = char(dec_val);
    decoded_str = [decoded_str, char_val];
end

min_len = min(length(bits), length(decoded));
errors = sum(bits(1:min_len) ~= decoded(1:min_len));
BER = errors / min_len;

fprintf('\n === РЕЗУЛЬТАТ === \n');
fprintf('Декодировано: "%s"\n', decoded_str);
fprintf('Ошибок: %d из %d\n', errors, min_len);
fprintf('BER: %.4f%%\n', BER*100);

%% ГРАФИКИ (Оформление как в исходном коде)

figure('Name', 'OFDM Анализ', 'Position', [100, 100, 1200, 800]);

% График 1: Спектр переданного сигнала с пилотами
subplot(5, 1, 1);
X_full_abs = abs(ofdm_spectrum_full);
plot(1:length(X_full_abs), X_full_abs, 'b-', 'LineWidth', 1.5);
hold on;
% Пилоты в глобальных координатах спектра (с учетом Nz слева)
pilot_ind_global = Nz + rs_sc;
% Корректировка индекса из-за DC нуля (он сдвигает правую часть на +1)
pilot_ind_global(pilot_ind_global > (Nz + half)) = pilot_ind_global(pilot_ind_global > (Nz + half)) + 1;

plot(pilot_ind_global, X_full_abs(pilot_ind_global), 'ro', 'MarkerSize', 6, 'MarkerFaceColor', 'r');
title('Спектр переданного символа', 'FontWeight', 'bold');
xlabel('Индекс поднесущей'); ylabel('Амплитуда');
grid on; legend('Данные + пилоты', 'Пилоты', 'Location', 'best');

% График 2: Спектр до эквалайзера
subplot(5, 1, 2);
plot(abs(informSpectrum), 'r-', 'LineWidth', 1.5);
title('Спектр принятого символа (до эквалайзера)', 'FontWeight', 'bold');
xlabel('Индекс поднесущей'); ylabel('Амплитуда'); grid on;

% График 3: Спектр после эквалайзера
subplot(5, 1, 3);
plot(abs(informSpectrumEQ), 'g-', 'LineWidth', 1.5);
title('Спектр принятого символа (после эквалайзера)', 'FontWeight', 'bold');
xlabel('Индекс поднесущей'); ylabel('Амплитуда'); grid on;

% График 4: Созвездие TX
subplot(5, 1, 4);
scatter(real(c), imag(c), 30, 'b', 'filled');
hold on;
ideal_points = (1/sqrt(2)) * [1+1j, -1+1j, -1-1j, 1-1j];
scatter(real(ideal_points), imag(ideal_points), 80, 'ro', 'LineWidth', 2);
title('Сигнальное созвездие (передатчик)', 'FontWeight', 'bold');
xlabel('In-phase (I)'); ylabel('Quadrature (Q)');
grid on; axis equal; legend('Переданные символы', 'Идеальные точки', 'Location', 'best');

% График 5: Созвездие RX
subplot(5, 1, 5);
scatter(real(modSymbRx), imag(modSymbRx), 30, 'g', 'filled');
hold on;
scatter(real(ideal_points), imag(ideal_points), 80, 'ro', 'LineWidth', 2);
title('Сигнальное созвездие (приемник)', 'FontWeight', 'bold');
xlabel('In-phase (I)'); ylabel('Quadrature (Q)');
grid on; axis equal; legend('Принятые символы', 'Идеальные точки', 'Location', 'best');

figure();
% График 6: АЧХ канала

plot(abs(EQ), 'm-', 'LineWidth', 1.5);
title('Оценка АЧХ канала', 'FontWeight', 'bold');
xlabel('Индекс поднесущей'); ylabel('|H(f)|'); grid on;

sgtitle(sprintf('OFDM Система: BER = %.2f%%', BER*100), 'FontSize', 14, 'FontWeight', 'bold');


%%  ФУНКЦИИ
function [interleaved, perm] = interleaver(bits)
    perm = randperm(length(bits));
    interleaved = bits(perm);
end

function deinterleaved = deinterleaver(bits, perm)
    inv_perm(perm) = 1:length(bits);
    deinterleaved = bits(inv_perm);
end