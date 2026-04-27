str_length = 8;
rand_str = randi([0, 1], 1, str_length);
fprintf('Случайная битовая строка:');
disp(rand_str);
fprintf('\n');

mod_type = 'qpsk';
c = mapper(rand_str, mod_type);
fprintf('Комплексная строка:');
disp(c);

bits = demapper(c, mod_type);
fprintf('Строка битовая:');
disp(bits);

function c = mapper(bits, mod_type)
    switch mod_type
        case 'qpsk',   bits_per_sym = 2;
        case '16qam',  bits_per_sym = 4;
        case '64qam',  bits_per_sym = 6;
        case '256qam', bits_per_sym = 8;
    end

    if mod(length(bits), bits_per_sym) ~= 0
        error('Длина битовой строки (%d) не кратна %d для %s', ...
              length(bits), bits_per_sym, mod_type);
    end
    c = [];

    switch mod_type
        case 'qpsk'
            for i = 1:2:length(bits)
                symbols = (1/sqrt(2)) * ((1 - 2*bits(i)) + 1j*(1 - 2*bits(i+1)));
                c = [c, symbols];
            end
            
        case '16qam'
            for i = 1:4:length(bits)
                re = (1-2*bits(i)) * (2 - (1 - 2*bits(i+2) )); 
                im = (1-2*bits(i+1)) * (2 - (1 - 2*bits(i+3) ));
                symbols = (re + 1j*im) / sqrt(10);
                c = [c, symbols];
            end
            
        case '64qam'
            for i = 1:6:length(bits)
                re = (1-2*bits(i)) * (4*bits(i+2) + 2*bits(i+4) + 1); 
                im = (1-2*bits(i+1)) * (4*bits(i+3) + 2*bits(i+5) + 1);
                symbols = (re + 1j*im) / sqrt(42);
                c = [c, symbols];
            end
            
        case '256qam'
            for i = 1:8:length(bits)
                re = (1-2*bits(i)) * (8*bits(i+2) + 4*bits(i+4) + 2*bits(i+6) + 1);
                im = (1-2*bits(i+1)) * (8*bits(i+3) + 4*bits(i+5) + 2*bits(i+7) + 1);
                symbols= (re + 1j*im) / sqrt(170);
                c = [c, symbols];
            end
    end
end

%%
function bits = demapper(c, mod_type)
    % Демодуляция символов в биты
    
    switch mod_type
        case 'qpsk',   bits_per_sym = 2; norm_factor = 1/sqrt(2);
        case '16qam',  bits_per_sym = 4; norm_factor = 1/sqrt(10);
        case '64qam',  bits_per_sym = 6; norm_factor = 1/sqrt(42);
        case '256qam', bits_per_sym = 8; norm_factor = 1/sqrt(170);
        otherwise, error('Неизвестный тип модуляции');
    end
    
    bits = [];
    
    for i = 1:length(c)
        sym = c(i);
        sym = sym / norm_factor;
        
        re = real(sym);
        im = imag(sym);
        
        switch mod_type
            case 'qpsk'
                % sym = (1-2*b1) + 1j*(1-2*b2)
                b1 = re < 0;  % если re < 0, значит 1-2*b1 = -1 -> b1 = 1
                b2 = im < 0;
                bits = [bits, b1, b2];
                
            case '16qam'
                % re = (1-2*b1)*(2 - (1-2*b3))
                % im = (1-2*b2)*(2 - (1-2*b4))
                
                % Определяем знак (b1 и b2)
                b1 = re < 0;
                b2 = im < 0;
                
                % Определяем амплитуду (b3 и b4)
                abs_re = abs(re);
                abs_im = abs(im);
                
                % Если abs = 1, то 2 - (1-2*b3) = 1 -> 1-2*b3 = 1 -> b3 = 0
                % Если abs = 3, то 2 - (1-2*b3) = 3 -> 1-2*b3 = -1 -> b3 = 1
                b3 = abs_re > 2;
                b4 = abs_im > 2;
                
                bits = [bits, b1, b2, b3, b4];
                
            case '64qam'
                % re = (1-2*b1)*(4*b3 + 2*b5 + 1)
                % im = (1-2*b2)*(4*b4 + 2*b6 + 1)
                
                % Знак
                b1 = re < 0;
                b2 = im < 0;
                
                abs_re = abs(re);
                abs_im = abs(im);
             
                if abs_re < 2
                    b3 = 0; b5 = 0;  
                elseif abs_re < 4
                    b3 = 0; b5 = 1;  
                elseif abs_re < 6
                    b3 = 1; b5 = 0;  
                else
                    b3 = 1; b5 = 1; 
                end
                
               
                if abs_im < 2
                    b4 = 0; b6 = 0;  
                elseif abs_im < 4
                    b4 = 0; b6 = 1;  
                elseif abs_im < 6
                    b4 = 1; b6 = 0;  
                else
                    b4 = 1; b6 = 1;  
                end
                
                bits = [bits, b1, b2, b3, b4, b5, b6];
                
            case '256qam'
                % re = (1-2*b1)*(8*b3 + 4*b5 + 2*b7 + 1)
                % im = (1-2*b2)*(8*b4 + 4*b6 + 2*b8 + 1)
                
                % Знак
                b1 = re < 0;
                b2 = im < 0;
                
                abs_re = abs(re);
                abs_im = abs(im);
  
                if abs_re < 2
                    b3=0; b5=0; b7=0;  
                elseif abs_re < 4
                    b3=0; b5=0; b7=1;  
                elseif abs_re < 6
                    b3=0; b5=1; b7=0;  
                elseif abs_re < 8
                    b3=0; b5=1; b7=1;
                elseif abs_re < 10
                    b3=1; b5=0; b7=0; 
                elseif abs_re < 12
                    b3=1; b5=0; b7=1;  
                elseif abs_re < 14
                    b3=1; b5=1; b7=0;  
                else
                    b3=1; b5=1; b7=1;  
                end
                
              
                if abs_im < 2
                    b4=0; b6=0; b8=0;  
                elseif abs_im < 4
                    b4=0; b6=0; b8=1;  
                elseif abs_im < 6
                    b4=0; b6=1; b8=0;  
                elseif abs_im < 8
                    b4=0; b6=1; b8=1;  
                elseif abs_im < 10
                    b4=1; b6=0; b8=0;  
                elseif abs_im < 12
                    b4=1; b6=0; b8=1;  
                elseif abs_im < 14
                    b4=1; b6=1; b8=0; 
                else
                    b4=1; b6=1; b8=1;  
                end
                
                bits = [bits, b1, b2, b3, b4, b5, b6, b7, b8];
        end
    end
    
    bits = double(bits);
end

%%function sym_OFDM = OFDM(symbols_str)
   