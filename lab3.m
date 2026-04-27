str_length = 10;
rand_str = randi([0, 1], 1, str_length);
fprintf('Случайная битовая строка:');
for i = 1:str_length
    fprintf('%d', rand_str(i));
end
fprintf('\n');
posl_bit = randperm(str_length, str_length);
fprintf('Последовательность бит: ')
for i = 1:str_length
    fprintf(' %d', posl_bit(i));
end
fprintf('\n');

perem_str = peremesh(rand_str, posl_bit);
fprintf('Прямое перемежение:');
fprintf('%d', perem_str);fprintf('\n');

deperem_str = depermesh(perem_str, posl_bit);
fprintf('Обратное перемежение:');
fprintf('%d', deperem_str);fprintf('\n');


%%
function p_str = peremesh(bits, posl)
   p_str = bits(posl);
end

%%
function d_str = depermesh(bites, posl)
    d_str = zeros(size(bites));
    d_str(posl) = bites;
end