str_length = 10;
rand_str = randi([0, 1], 1, str_length);
fprintf('Случайная битовая строка:');
for i = 1:str_length
    fprintf('%d', rand_str(i));
end
fprintf('\n');

svert_str = sv_coder(rand_str);
fprintf('Закодированная строка:');
fprintf('%d', svert_str);fprintf('\n');

trellis = poly2trellis(7, [171 133]);  
decoded = vitdec(svert_str, trellis, str_length, 'trunc', 'hard');
fprintf('Декодированная строка: '); fprintf('%d', decoded); fprintf('\n');


%%
function coded_str = sv_coder(bits)
    % Полиномы
    g1 = [1 1 1 1 0 0 1];   
    g2 = [1 0 1 1 0 1 1];   
    
    K = length(g1); 
    reg = zeros(1, K-1);     
    coded_str = [];
    
    for i = 1:length(bits)
        u = bits(i);
        sost = [u, reg];     % текущее состояние
        
        % XOR по полиному:
        out1 = 0;
        out2 = 0;
        for j = 1:K
            if g1(j) == 1
                out1 = xor(out1, sost(j));
            end
            if g2(j) == 1
                out2 = xor(out2, sost(j));
            end
        end
        
        coded_str = [coded_str, out1, out2];
        reg = [u, reg(1:end-1)]; % сдвиг
    end
end
