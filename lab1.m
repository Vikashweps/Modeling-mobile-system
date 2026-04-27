alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
str_length = 55;
random_str = 'Hello Sibsutis Hello Sibsutis Hello Sibsutis Hello Subs';
disp(random_str);

bin_str = coder(random_str);
disp('Закодированная строка:');
disp(bin_str);
        
simb_str = decoder(bin_str);
disp('Раскодированная строка:');
disp(simb_str);

function bin_str = coder(random_str)
    alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
    bin_str = '';
    for i = 1:length(random_str)
        sim = random_str(i);
        pos = find(alphabet == sim, 1);
    
        if isempty(pos)
                error('Символ "%c" не найден в алфавите!', sim);
        end
        bits = dec2bin(pos - 1, 6);
        bin_str = [bin_str, bits];
    end
end

function simb_str = decoder(bin_str2)
    alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789. ';
    simb_str = '';
    for i = 1:6:length(bin_str2)
        bitik = bin_str2(i:i+5);
        sim =  bin2dec(bitik);
        simb_str = [simb_str, alphabet(sim + 1)];
    end    
end