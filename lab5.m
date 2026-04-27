% Параметры
Tcp = 1/8;  % Длина префикса
RS = 3; % Шаг опорных поднесущих
BW = 13; % МГц
f = 1.7; % ГГЦ
alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
N = 55; %Длина сообщения

random_str = 'Hello Sibsutis Hello Sibsutis Hello Sibsutis Hello Subs';
disp('Исходное сообщение:');
disp(random_str)
fprintf('Длина: %d символов\n', N);

bin_str = coder(random_str);
fprintf('Битовая строка: %d бит\n', length(bin_str));


c = mapper(bin_str);
fprintf('Комплексные символы: %d символов\n', length(c));


fprintf('\nПАРАМЕТРЫ МОДЕЛИ \n');
fprintf('Длина циклического префикса Tcp = %s\n', rat(Tcp));
fprintf('Шаг опорных поднесущих ΔRS = %d\n', RS);
fprintf('Полоса сигнала B = %d МГц\n', BW);
fprintf('Несущая частота = %.1f ГГц\n\n', f);

sym_OFDM = OFDM(c, RS, Tcp);
fprintf('Длина OFDM-символа: %d отсчётов\n', length(sym_OFDM));
fprintf('Первые 10 отсчётов:\n');
for i = 1:min(10, length(sym_OFDM))
    fprintf('  sym(%2d) = %.6f %+.6fi\n', i, real(sym_OFDM(i)), imag(sym_OFDM(i)));
end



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


%%
function sym_OFDM = OFDM(c, RS, Tcp)                
    N_pilots = floor(length(c) / RS);      % пилоты
    N_active = length(c) + N_pilots;        % активные поднесущие (данные + пилоты)
    
    C = 1/4; % для вычисления кол-ва нулей
    N_Z = round(C * N_active);  % кол-вo нулей      
    
    signal = 2 * N_Z + N_active; % Общая длина

    fprintf('Количество опорных сигналов (пилоты): %d\n', N_pilots);
    fprintf('Всего активных поднесущих: %d\n', N_active);
    fprintf('Коэффициент C = %s\n', rat(C));
    fprintf('Количество нулевых поднесущих (слева): %d\n', N_Z);
    fprintf('Количество нулевых поднесущих (справа): %d\n', N_Z);
    fprintf('Всего нулевых поднесущих: %d\n', 2*N_Z);
    fprintf('Общая длина OFDM-символа (частотная область): %d\n', signal);

    % Создаём полный частотный вектор (с нулями по краям)
    X_full = zeros(1, signal);
    
    % Активная зона: от N_Z+1 до N_Z+N_active
    active_start = N_Z + 1;
    
    % Индексы пилотов 
    pilot_ind_local = 1 : RS : N_active;
    if length(pilot_ind_local) > N_pilots
        pilot_ind_local = pilot_ind_local(1:N_pilots);
    end

    pilot_ind_global = active_start - 1 + pilot_ind_local;
    fprintf('\nИндексы опорных поднесущих: ');
    fprintf('%d ', pilot_ind_global);
    fprintf('\n бит: %d ', length(pilot_ind_global));
    fprintf('\n');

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

