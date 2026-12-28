
library ieee;
use ieee.std_logic_1164.all;
use work.aes_pkg.all;

entity aes128_enc is
    port (
        clk       : in  std_logic;
        rst_n     : in  std_logic;
        start     : in  std_logic; -- =1 lênh bat ?au ma hoa
        key       : in  std_logic_vector(127 downto 0); -- khoa gôc
        block_in  : in  std_logic_vector(127 downto 0);   -- plaintext
        block_out : out std_logic_vector(127 downto 0);   -- ciphertext
        done      : out std_logic;-- =1 báo  tinh xong 10 vong ma hoa 
        busy      : out std_logic  --= 1 loi aess dang tinh
    );
end entity aes128_enc;

architecture rtl of aes128_enc is
signal state     : block_t := (others => '0');   -- 16 byte dang mã hoá
signal round_key : block_t := (others => '0');   -- luu khoa vong vua lam xong
signal round     : integer range 0 to 10 := 0;   -- so thu tu vong ma hoa 
signal running   : std_logic := '0';             -- 1 = ?ang tính, 0 = ?ang r?nh

    signal next_key  : block_t;    --       chua ket qua tinh khoa vong moi               
    signal next_state: block_t;      -- chua ket qua du lieu moi                     
begin
--tinh khoa vong moi 
    next_key <= next_round_key(round_key, rcon(round));
--tinh toan du lieu moi
    next_state <= shift_rows(sub_bytes(state)) xor next_key when round = 10 else
                  mix_columns(shift_rows(sub_bytes(state))) xor next_key;
-------
    process(clk)
    begin
        if rising_edge(clk) then
            done <= '0';
            if rst_n = '0' then
                running <= '0';
                round   <= 0;
                
                
-- khoi dieu khien 10 vong ma hoa 
            elsif running = '0' then
                if start = '1' then
                    state     <= block_in xor key;    -- 16byte d? lieu dau vao xor khoa goc
                    round_key <= key;-- luu khoa goc
                    round     <= 1;
                    running   <= '1';
                end if;
            else
                state     <= next_state;-- luu du lieu vua tinh
                round_key <= next_key;-- luu khoa vong vua tinh
                if round = 10 then
                    running <= '0';
                    done    <= '1';                  
                else
                    round <= round + 1;
                end if;
            end if;
        end if;
    end process;

    block_out <= state;
    busy      <= running;

end architecture rtl;
