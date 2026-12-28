
library ieee;                                           
use ieee.std_logic_1164.all;                             
use ieee.numeric_std.all;                                 

package aes_pkg is                                       
    subtype byte_t  is std_logic_vector(7 downto 0);      -- dat ten byte_t cho 1 byte = 8 bit
    subtype block_t is std_logic_vector(127 downto 0);    -- dat ten block_t cho 16 byte = 128 bit
--khai bao cac ham 
    function get_byte(s : block_t; i : natural) return byte_t;  -- lay byte thu i
    function sbox(b : byte_t) return byte_t;              -- tra S-box 1 byte
    function xtime(b : byte_t) return byte_t;             -- nhan 2
    function sub_bytes(s : block_t) return block_t;       -- buoc thay
    function shift_rows(s : block_t) return block_t;      -- buoc dich
    function mix_columns(s : block_t) return block_t;     -- buoc tron
    function rcon(round : natural) return byte_t;         -- hang so cua vong
    function next_round_key(rk : block_t; rc : byte_t) return block_t;  -- tinh khoa vong moi
end package aes_pkg;                                      


-- BANG S-BOX
package body aes_pkg is                                   
    type sbox_t is array (0 to 255) of byte_t;            -- kieu bang co 256 o, moi o 1 byte
    constant SBOX_TABLE : sbox_t := (                     
        x"63", x"7C", x"77", x"7B", x"F2", x"6B", x"6F", x"C5", x"30", x"01", x"67", x"2B", x"FE", x"D7", x"AB", x"76",  -- hang 0
        x"CA", x"82", x"C9", x"7D", x"FA", x"59", x"47", x"F0", x"AD", x"D4", x"A2", x"AF", x"9C", x"A4", x"72", x"C0",  -- hang 1
        x"B7", x"FD", x"93", x"26", x"36", x"3F", x"F7", x"CC", x"34", x"A5", x"E5", x"F1", x"71", x"D8", x"31", x"15",  -- hang 2
        x"04", x"C7", x"23", x"C3", x"18", x"96", x"05", x"9A", x"07", x"12", x"80", x"E2", x"EB", x"27", x"B2", x"75",  -- hang 3
        x"09", x"83", x"2C", x"1A", x"1B", x"6E", x"5A", x"A0", x"52", x"3B", x"D6", x"B3", x"29", x"E3", x"2F", x"84",  -- hang 4
        x"53", x"D1", x"00", x"ED", x"20", x"FC", x"B1", x"5B", x"6A", x"CB", x"BE", x"39", x"4A", x"4C", x"58", x"CF",  -- hang 5
        x"D0", x"EF", x"AA", x"FB", x"43", x"4D", x"33", x"85", x"45", x"F9", x"02", x"7F", x"50", x"3C", x"9F", x"A8",  -- hang 6
        x"51", x"A3", x"40", x"8F", x"92", x"9D", x"38", x"F5", x"BC", x"B6", x"DA", x"21", x"10", x"FF", x"F3", x"D2",  -- hang 7
        x"CD", x"0C", x"13", x"EC", x"5F", x"97", x"44", x"17", x"C4", x"A7", x"7E", x"3D", x"64", x"5D", x"19", x"73",  -- hang 8
        x"60", x"81", x"4F", x"DC", x"22", x"2A", x"90", x"88", x"46", x"EE", x"B8", x"14", x"DE", x"5E", x"0B", x"DB",  -- hang 9
        x"E0", x"32", x"3A", x"0A", x"49", x"06", x"24", x"5C", x"C2", x"D3", x"AC", x"62", x"91", x"95", x"E4", x"79",  -- hang A
        x"E7", x"C8", x"37", x"6D", x"8D", x"D5", x"4E", x"A9", x"6C", x"56", x"F4", x"EA", x"65", x"7A", x"AE", x"08",  -- hang B
        x"BA", x"78", x"25", x"2E", x"1C", x"A6", x"B4", x"C6", x"E8", x"DD", x"74", x"1F", x"4B", x"BD", x"8B", x"8A",  -- hang C
        x"70", x"3E", x"B5", x"66", x"48", x"03", x"F6", x"0E", x"61", x"35", x"57", x"B9", x"86", x"C1", x"1D", x"9E",  -- hang D
        x"E1", x"F8", x"98", x"11", x"69", x"D9", x"8E", x"94", x"9B", x"1E", x"87", x"E9", x"CE", x"55", x"28", x"DF",  -- hang E
        x"8C", x"A1", x"89", x"0D", x"BF", x"E6", x"42", x"68", x"41", x"99", x"2D", x"0F", x"B0", x"54", x"BB", x"16"    );  -- hang F

--======================================================================
-- KHOI 4: LAY 1 BYTE RA KHOI 16 BYTE AES
--======================================================================
    function get_byte(s : block_t; i : natural) return byte_t is  
        variable r : byte_t;                             
    begin                                                 
        r := s(127 - 8 * i downto 120 - 8 * i);           
        return r;                                  
    end function;                                         
--======================================================================
-- KHOI 5: TRA BANG S-BOX CHO 1 BYTE
-- Dua vao 1 byte, tra ra byte thay the. Vi du DB ra B9.
--======================================================================
    function sbox(b : byte_t) return byte_t is         
    begin                                                
        return SBOX_TABLE(to_integer(unsigned(b)));   
    end function;                                        
--======================================================================
-- KHOI 6: NHAN 2 CHO 1 BYTE
--======================================================================
    function xtime(b : byte_t) return byte_t is           
        variable r : byte_t;                              
    begin                                                 
        r := b(6 downto 0) & '0';  -- bo bit cao nhat, them 0 vao cuoi = dich trai 1 bit
        if b(7) = '1' then                    -- neu bit vua bi day ra la 1
            r := r xor x"1B";                 -- thi XOR them 1B (AES quy dinh)
        end if;                               -- bit do la 0 thi khong lam gi them
        return r;                                         
    end function;                                        

--======================================================================
-- KHOI 7: (SubBytes)
-- Thay ca 16 byte theo bang S-box, vi tri giu nguyen.
--======================================================================
    function sub_bytes(s : block_t) return block_t is     -- vao: 16 byte, ra: 16 byte
        variable r : block_t;                             
    begin                                                 
        for i in 0 to 15 loop                             -- lam cho du 16 byte
            r(127 - 8 * i downto 120 - 8 * i) := sbox(get_byte(s, i));-- lay byte i tu khoi s, tra bang
        end loop;                                     
        return r;                                         
    end function;                                         
--======================================================================
-- KHOI 8: (ShiftRows)
-- Hang 0 giu nguyen, hang 1, 2, 3 dich sang trai 1, 2, 3 o.
--======================================================================
    function shift_rows(s : block_t) return block_t is    -- vao: 16 byte, ra: 16 byte
        variable r : block_t;-- chua 16 byte sau khi dich                            
    begin                                                 
        for c in 0 to 3 loop                              
            for row in 0 to 3 loop                       
                r(127 - 8 * (row + 4 * c) downto 120 - 8 * (row + 4 * c)) :=  
                    get_byte(s, row + 4 * ((c + row) mod 4));  
            end loop;                                  
        end loop;                                      
        return r;                                         
    end function;                                        
--======================================================================
-- KHOI 9: (MixColumns)
-- Lay tung cot 4 byte nhan voi bang he so, ra 4 byte moi:
--     2 3 1 1
--     1 2 3 1
--     1 1 2 3
--     3 1 1 2
-- Nhan 1: giu nguyen. Nhan 2: xtime(a). Nhan 3: xtime(a) xor a.
--======================================================================
    function mix_columns(s : block_t) return block_t is   -- vao: 16 byte, ra: 16 byte
        variable r              : block_t;                
        variable a0, a1, a2, a3 : byte_t;                 -- 4 byte cu cua mot cot
    begin                                             
        for c in 0 to 3 loop                              -- lam cho du 4 cot
            a0 := get_byte(s, 4 * c);                     -- byte thu nhat cua cot c
            a1 := get_byte(s, 4 * c + 1);                 -- byte thu hai
            a2 := get_byte(s, 4 * c + 2);                 -- byte thu ba
            a3 := get_byte(s, 4 * c + 3);                 -- byte thu tu
            -- byte moi 1, he so 2 3 1 1:  2*a0 xor 3*a1 xor a2 xor a3
            r(127 - 32 * c downto 120 - 32 * c) := xtime(a0) xor (xtime(a1) xor a1) xor a2 xor a3;
            -- byte moi 2, he so 1 2 3 1:  a0 xor 2*a1 xor 3*a2 xor a3
            r(119 - 32 * c downto 112 - 32 * c) := a0 xor xtime(a1) xor (xtime(a2) xor a2) xor a3;
            -- byte moi 3, he so 1 1 2 3:  a0 xor a1 xor 2*a2 xor 3*a3
            r(111 - 32 * c downto 104 - 32 * c) := a0 xor a1 xor xtime(a2) xor (xtime(a3) xor a3);
            -- byte moi 4, he so 3 1 1 2:  3*a0 xor a1 xor a2 xor 2*a3
            r(103 - 32 * c downto  96 - 32 * c) := (xtime(a0) xor a0) xor a1 xor a2 xor xtime(a3);
        end loop;                                         -- het 4 cot
        return r;                                        
    end function;                                         

--======================================================================
-- KHOI 10: HANG SO CUA TUNG VONG (Rcon)
-- Dua vao so vong, tra ra hang so AES quy dinh cho vong do.
-- Dung khi tinh khoa vong o khoi 11.
--======================================================================
    function rcon(round : natural) return byte_t is       -- vao: so vong, ra: 1 byte
    begin                                                 
        case round is                                     
            when 1      => return x"01";                  -- vong 1
            when 2      => return x"02";                  -- vong 2
            when 3      => return x"04";                  -- vong 3
            when 4      => return x"08";                  -- vong 4
            when 5      => return x"10";                  -- vong 5
            when 6      => return x"20";                  -- vong 6
            when 7      => return x"40";                  -- vong 7
            when 8      => return x"80";                  -- vong 8
            when 9      => return x"1B";                  -- vong 9
            when 10     => return x"36";                  -- vong 10
            when others => return x"00";                  -- so khac 1 den 10 thi tra ve 00
        end case;                                         
    end function;                                        

--======================================================================
-- KHOI 11: TINH KHOA VONG MOI
-- Dua vao khoa cua vong truoc (rk) va hang so (rc), tra ra khoa vong moi.
--======================================================================
    function next_round_key(rk : block_t; rc : byte_t) return block_t is  -- vao: khoa cu va hang so, ra: khoa moi
        variable w0, w1, w2, w3, temp : std_logic_vector(31 downto 0);  -- 4 nhom cua khoa cu va bien tam temp
        variable w4, w5, w6, w7       : std_logic_vector(31 downto 0);  -- 4 nhom cua khoa moi
        variable r                    : block_t;          
    begin                                                 
        -- viec 1: cat khoa cu thanh 4 nhom, moi nhom 4 byte
        w0 := rk(127 downto 96);                          -- nhom 1 cua khoa cu
        w1 := rk(95 downto 64);                           -- nhom 2
        w2 := rk(63 downto 32);                           -- nhom 3
        w3 := rk(31 downto 0);                            -- nhom 4

        -- viec 2: bien doi nhom 4 (w3): dua byte dau xuong cuoi, tra S-box tung byte,
        -- rieng byte dung dau XOR them hang so rc.
        temp := (sbox(w3(23 downto 16)) xor rc) & sbox(w3(15 downto 8)) &
                sbox(w3(7 downto 0)) & sbox(w3(31 downto 24));
        -- viec 3: XOR lan luot, ket qua dong tren dung cho dong duoi
        w4 := w0 xor temp;                                -- nhom 1 moi = nhom 1 cu XOR temp
        w5 := w1 xor w4;                                  -- nhom 2 moi = nhom 2 cu XOR nhom 1 moi
        w6 := w2 xor w5;                                  -- nhom 3 moi = nhom 3 cu XOR nhom 2 moi
        w7 := w3 xor w6;                                  -- nhom 4 moi = nhom 4 cu XOR nhom 3 moi
        r := w4 & w5 & w6 & w7;                           -- ghep 4 nhom lai thanh khoa moi 16 byte
        return r;                                         
    end function;                                         

end package body aes_pkg;                                
