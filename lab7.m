% Параметры
Tcp = 1/8;
RS = 3;
BW = 13;
f = 1.7;
alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
N = 55;
N_b = 7;
Ts = 1/(BW*1e6);
N_0_dB = 10;

str = 'Hello Sibsutis Hello Sibsutis Hello Sibsutis Hello Subs';
disp(str);
fprintf('Длина: %d символов\n', N);

bin_str = coder(str);
fprintf('Битовая строка: %d бит\n', length(bin_str));

bits_original = zeros(1, length(bin_str));
for i = 1:length(bin_str)
    bits_original(i) = str2double(bin_str(i));
end
fprintf('Преобразовано в числа: %d бит\n', length(bits_original));

svert_str = sv_coder(bits_original);
fprintf('Помехоустойчивое кодирование: %d бит\n', length(svert_str));

posl_bit = randperm(length(svert_str));
perem_str = peremesh(svert_str, posl_bit);
fprintf('Прямое перемежение: %d бит\n', length(perem_str));

c = mapper(perem_str);
fprintf('Комплексные символы: %d символов\n', length(c));

[sym_OFDM, control] = OFDM(c, RS, Tcp);
fprintf('После OFDM: %d отсчётов\n', length(sym_OFDM));
fprintf('Пилотов: %d, Активных поднесущих: %d\n', length(control.rs_sc), control.N_active);
sym_OFDM = sym_OFDM / sqrt(mean(abs(sym_OFDM).^2));

model = ABGSH(sym_OFDM, N_b, f, Ts, N_0_dB);
fprintf('Канал передачи: %d отсчётов\n', length(model));

[c_eq, H_est] = OFDM_demod(model, control);
fprintf('После демодуляции: %d символов\n', length(c_eq));

bits = demapper(c_eq);
fprintf('Строка битовая: %d бит\n', length(bits));

deperem_str = depermesh(bits, posl_bit);
fprintf('Обратное перемежение: %d бит\n', length(deperem_str));

trellis = poly2trellis(7, [171 133]);
decoded = vitdec(deperem_str, trellis, length(bits_original), 'trunc', 'hard');
fprintf('Декодированная строка (Витерби): %d бит\n', length(decoded));

fprintf('\n РЕЗУЛЬТАТ \n');
errors = sum(bits_original ~= decoded);
fprintf('Всего бит: %d\n', length(bits_original));
fprintf('Ошибок: %d\n', errors);

if errors == 0
    disp(' ПЕРЕДАЧА БЕЗ ОШИБОК!');
else
    disp(' ЕСТЬ ОШИБКИ ПЕРЕДАЧИ');
    fprintf('\nПервые 50 исходных бит:\n');
    fprintf('%d', bits_original(1:min(50, end)));
    fprintf('\nПервые 50 декодированных бит:\n');
    fprintf('%d', decoded(1:min(50, end)));
    fprintf('\n');
end

simb_str = decoder(decoded);
disp('Раскодированная строка:');
disp(simb_str);

% ФУНКЦИИ
function bin_str = coder(str)
    alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
    bin_str = '';
    for i = 1:length(str)
        sim = str(i);
        pos = find(alphabet == sim, 1);
        if isempty(pos)
            error('Символ "%c" не найден в алфавите!', sim);
        end
        bits = dec2bin(pos - 1, 6);
        bin_str = [bin_str, bits];
    end
end

function coded_str = sv_coder(bits)
    g1 = [1 1 1 1 0 0 1];
    g2 = [1 0 1 1 0 1 1];
    K = length(g1);
    reg = zeros(1, K-1);
    coded_str = [];
    for i = 1:length(bits)
        u = bits(i);
        sost = [u, reg];
        out1 = 0; out2 = 0;
        for j = 1:K
            if g1(j) == 1, out1 = xor(out1, sost(j)); end
            if g2(j) == 1, out2 = xor(out2, sost(j)); end
        end
        coded_str = [coded_str, out1, out2];
        reg = [u, reg(1:end-1)];
    end
end

function p_str = peremesh(bits, posl)
   p_str = bits(posl);
end

function c = mapper(bits)
    c = [];
    bits = double(bits);
    if mod(length(bits), 2) ~= 0
        bits = [bits, 0];
    end
    for i = 1:2:length(bits)-1
        symbols = (1/sqrt(2)) * ((1 - 2*bits(i)) + 1j*(1 - 2*bits(i+1)));
        c = [c, symbols];
    end
end

function [sym_OFDM, control] = OFDM(c, RS, Tcp)
    N_pilots = ceil(length(c) / RS);
    N_active = length(c) + N_pilots;
    C = 1/4;
    N_Z = round(C * N_active);
    signal_length = 2 * N_Z + N_active;
    N_cp = round(Tcp * signal_length);
    
    pilot_ind_local = 1 : RS : N_active;
    if length(pilot_ind_local) > N_pilots
        pilot_ind_local = pilot_ind_local(1:N_pilots);
    end
    data_ind_local = setdiff(1:N_active, pilot_ind_local);
    pilot_val = (1/sqrt(2)) + 1j*(1/sqrt(2));
    
    X_active = zeros(1, N_active);
    X_active(pilot_ind_local) = pilot_val;
    X_active(data_ind_local) = c;
    X_full = [zeros(1, N_Z), X_active, zeros(1, N_Z)];
    s_time = ifft(X_full);
    
    if N_cp > length(s_time)
        N_cp = length(s_time);
    end
    cp = s_time(end - N_cp + 1 : end);
    sym_OFDM = [cp, s_time];
    
    control.cp_size = N_cp;
    control.N_Z = N_Z;
    control.N_active = N_active;
    control.rs_sc = pilot_ind_local;
    control.rs_val = pilot_val * ones(1, length(pilot_ind_local));
    control.rs_step = RS;
    control.data_sc = data_ind_local;
end

function S_rx = ABGSH(sym_OFDM, N_b, f, Ts, SNR_dB)
    c = 3e8;
    L = length(sym_OFDM);
    f = f * 1e9;
    D = randi([10, 500], 1, N_b);
    D = sort(D);
    max_tau = round((D(end) - D(1)) / (c * Ts));
    S_mpy = zeros(1, L + max_tau);
    G_values = zeros(1, N_b);
    
    for i = 1:N_b
        tau_i = round((D(i) - D(1)) / (c * Ts));
        G_i = c / (4 * pi * D(i) * f);
        G_values(i) = G_i;
        if tau_i < L
            S_i = zeros(1, length(S_mpy));
            S_i(tau_i + 1 : tau_i + L) = sym_OFDM * G_i;
            S_mpy = S_mpy + S_i;
        end
    end
    
    P_original = mean(abs(sym_OFDM).^2);
    P_current = mean(abs(S_mpy).^2);
    gain = sqrt(P_original / P_current);
    S_mpy = S_mpy * gain;
    
    signal_power = mean(abs(S_mpy).^2);
    noise_power = signal_power / (10^(SNR_dB/10));
    n = sqrt(noise_power/2) * (randn(size(S_mpy)) + 1j*randn(size(S_mpy)));
    
    S_rx_full = S_mpy + n;
    S_rx = S_rx_full(1:min(L, length(S_rx_full)));
    
    P_in = mean(abs(sym_OFDM).^2);
    P_out = mean(abs(S_rx).^2);
    P_noise = mean(abs(n).^2);
    
    fprintf('\n ПАРАМЕТРЫ КАНАЛА \n');
    fprintf('SNR на входе: %.2f дБ\n', SNR_dB);
    fprintf('SNR на выходе: %.2f дБ\n\n', 10*log10(P_out/P_noise));
   
end

function [modSymbRx, H_est] = OFDM_demod(input, control)
    cp_size = control.cp_size;
    if length(input) <= cp_size
        error('Ошибка: длина входного сигнала меньше размера CP');
    end
    s_no_cp = input(cp_size + 1 : end);
    X_freq = fft(s_no_cp);
    
    N_Z = control.N_Z;
    N_active = control.N_active;
    if length(X_freq) < N_Z + N_active + N_Z
        error('Ошибка: длина FFT меньше ожидаемой');
    end
    X_active = X_freq(N_Z + 1 : N_Z + N_active);
    
    rs_sc = control.rs_sc;
    rs_val = control.rs_val;
    if max(rs_sc) > length(X_active)
        error('Ошибка: индексы пилотов выходят за пределы X_active');
    end
    
    R_rx = X_active(rs_sc);
    H_pilot = R_rx ./ rs_val;
    N_pilots = length(H_pilot);
    EQ = zeros(1, N_active);
    
    if N_pilots >= 2
        for i = 1 : N_pilots - 1
            start_idx = rs_sc(i);
            end_idx = rs_sc(i+1);
            if end_idx > start_idx
                step = (H_pilot(i+1) - H_pilot(i)) / (end_idx - start_idx);
                for k = start_idx : end_idx
                    EQ(k) = H_pilot(i) + step * (k - start_idx);
                end
            end
        end
        EQ(1 : rs_sc(1)) = H_pilot(1);
        EQ(rs_sc(end) : end) = H_pilot(end);
    else
        EQ(:) = H_pilot(1);
    end
    
    EQ(abs(EQ) < 0.001) = 1;
    X_eq = X_active ./ EQ;
    data_sc = control.data_sc;
    if max(data_sc) > length(X_eq)
        error('Ошибка: индексы данных выходят за пределы X_eq');
    end
    
    modSymbRx = X_eq(data_sc);
    H_est = EQ;
end

function bits = demapper(c)
    bits = [];
    for i = 1:length(c)
        sym = c(i);
        b1 = real(sym) < 0;
        b2 = imag(sym) < 0;
        bits = [bits, b1, b2];
    end
    bits = double(bits);
end

function d_str = depermesh(bits, posl)
    d_str = zeros(size(bits));
    d_str(posl) = bits;
end

function simb_str = decoder(bits)
    alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
    simb_str = '';
    bits = double(bits);
    for i = 1:6:length(bits)-5
        val = 0;
        for j = 0:5
            val = val * 2 + bits(i+j);
        end
        simb_str = [simb_str, alphabet(val + 1)];
    end
end