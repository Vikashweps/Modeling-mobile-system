% Параметры
Tcp = 1/8;  % Длина префикса
RS = 3; % Шаг опорных поднесущих
BW = 13; % МГц
f = 1.7; % ГГЦ
alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
N = 55; %Длина сообщения

N_b = 7;    % кол - во лучей
N_0 = -40;  % Мощность шума в дБ
Ts = 1/BW ; % длительность дискр отсчета

str = 'Hello Sibsutis Hello Sibsutis Hello Sibsutis Hello Subs';
disp(str);
fprintf('Длина: %d символов\n', N);


bin_str = coder(str);
fprintf('Битовая строка: %d бит\n', length(bin_str));

c = mapper(bin_str);
fprintf('Комплексные символы: %d символов\n', length(c));

sym_OFDM = OFDM(c, RS, Tcp);
fprintf('Длина OFDM-символа: %d отсчётов\n', length(sym_OFDM));
fprintf('Первые 10 отсчётов:\n');
for i = 1:min(10, length(sym_OFDM))
    fprintf('  sym(%2d) = %.6f %+.6fi\n', i, real(sym_OFDM(i)), imag(sym_OFDM(i)));
end


model = ABGSH(sym_OFDM, N_b, f, Ts, N_0);


%%
function bin_str = coder(str)
    alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
    bin_str = '';
    for i = 1:length(str)
        sim = str(i);
        pos = find(alphabet == sim, 1);
    
        if isempty(pos)
                error('Символ"%c" не найден в алфавите!', sim);
        end
        bits = dec2bin(pos - 1, 6);
        bin_str = [bin_str, bits];
    end
end



%%
function c = mapper(bits)
    c = [];
            for i = 1:2:length(bits)
                b1 = str2double(bits(i));
                b2 = str2double(bits(i+1));
                symbols = (1/sqrt(2)) * ((1 - 2*b1) + 1j*(1 - 2*b2));
                c = [c, symbols];
            end  
            
end



%%
function sym_OFDM = OFDM(c, RS, Tcp)                
    N_pilots = floor(length(c) / RS);       % пилоты
    N_active = length(c) + N_pilots;        % активные поднесущие (данные + пилоты)
    
    C = 1/4; 
    N_Z = round(C * N_active);  % кол-вo нулей      
    signal = 2 * N_Z + N_active;
    
    X_full = zeros(1, signal); % Создаём полный частотный вектор (с нулями по краям)
    active_start = N_Z + 1;
    
    % Индексы пилотов 
    pilot_ind_local = 1 : RS : N_active;
    if length(pilot_ind_local) > N_pilots
        pilot_ind_local = pilot_ind_local(1:N_pilots);
    end

    pilot_ind_global = active_start - 1 + pilot_ind_local;
    
    % Опорный сигнал
    pilot_val = 1;
    X_full(pilot_ind_global) = pilot_val;
    
    data_ind_local = setdiff(1:N_active, pilot_ind_local);
    if length(data_ind_local) ~= length(c)
        error('Ошибка: не совпадает количество мест для данных.');
    end
    
    data_ind_global = active_start - 1 + data_ind_local;
    X_full(data_ind_global) = c;
    
    % IFFT
    s_time = ifft(X_full);
    
    % Циклический префикс
    N_cp = round(Tcp * length(s_time));
    if N_cp > length(s_time)
        N_cp = length(s_time);
    end
    cp = s_time(end - N_cp + 1 : end);
    sym_OFDM = [cp, s_time];
end

%%
function S_rx = ABGSH(sym_OFDM, N_b, f, Ts, N_0)
c = 3e8;                    % скорость света 
L = length(sym_OFDM);       % длина сигнала с выхода передатчика
f = f * 1e9; 
D = randi([10,500], 1, N_b) ; % протяженность луча (м); 
D = sort(D);
S_mpy = zeros(1, L + round((D(end) - D(1)) / (c * Ts))); 

info = struct('D', D, 'tau', zeros(1,N_b), 'G', zeros(1,N_b));  
fprintf('\n Параметры многолучевого канала \n');
fprintf('Луч | Расстояние D (м) | Задержка τ (отсч.) | Ослабление G \n');

    for i = 1:N_b
         tau_i = round((D(i) - D(1)) / (c * Ts)); % Задержка в отсчетах (округляем до целого)
         G_i = c / (4 * pi * D(i) * f); % величина затухания 
         S_i = zeros(1, length(S_mpy));  % Формирование сигнала луча с задержкой
         
         info.tau(i) = tau_i;
         info.G(i) = G_i;
         fprintf('\n %2d | %16.2f | %17d | %12.6f | %6.2f\n',i, D(i), tau_i, G_i);

         if tau_i < L
            S_i(tau_i + 1 : tau_i + L) = sym_OFDM * G_i;
         end
         S_mpy = S_mpy + S_i;
    end
    
    n = wgn(length(S_mpy), 1, N_0, 'complex');

    S_rx_full = S_mpy + n;
    
    % Вырезаем первые L отсчетов 
    S_rx = zeros(1, L);
    end_idx = min(L, length(S_rx_full));
    S_rx(1:end_idx) = S_rx_full(1:end_idx);

    P_in = mean(abs(sym_OFDM).^2);
    P_out = mean(abs(S_rx).^2);
   
    fprintf('\n Мощность сигнала:\n');
    fprintf('На входе:  %.2f дБ\n', 10*log10(P_in));
    fprintf('На выходе: %.2f дБ\n', 10*log10(P_out));
    fprintf('Потери:    %.2f дБ\n', 10*log10(P_out/P_in));  
end