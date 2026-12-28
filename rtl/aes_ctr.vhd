--dieu khien aesenc tao ra day khoa va cung cap tung byte khoa de ma hoa uart 
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity aes_ctr is
    generic (
        AES_KEY : std_logic_vector(127 downto 0);   -- khoa bi mât
        AES_IV  : std_logic_vector(127 downto 0)    -- sô dem ban dau   
    );
    port (
        clk      : in  std_logic;
        rst_n    : in  std_logic;                  
        next_key : in  std_logic; -- =1 chuyen qua byte khoa tiep theo
        key      : out std_logic_vector(7 downto 0); -- byte khoa hien  t?i d??c xuat ra
        ready    : out std_logic   --=1 byte khoa san sang                 
    );
end entity aes_ctr;

architecture rtl of aes_ctr is
    signal counter    : unsigned(127 downto 0) := unsigned(AES_IV);
    signal keystream  : std_logic_vector(127 downto 0) := (others => '0');  -- luu 16byte loi khoa dung dan
    signal bytes_left : integer range 0 to 16 := 0;  -- moi lan dung 1 byte khoa , byte left giam 1    
    signal need_block : std_logic := '1'; -- tao mot khoi day khoa moi              

    signal aes_start  : std_logic;
    signal aes_out    : std_logic_vector(127 downto 0);-- luu 16 byte khoa tao ra tu enc l?u vao keytream
    signal aes_done   : std_logic;
    signal aes_busy   : std_logic;
begin
-- noi loi aes128enc vao ctr

    u_aes : entity work.aes128_enc
        port map (
            clk       => clk,
            rst_n     => rst_n,
            start     => aes_start,
            key       => AES_KEY,
            block_in  => std_logic_vector(counter),   
            block_out => aes_out,
            done      => aes_done,
            busy      => aes_busy
        );
-- dieu kien de bat dau ma hoa : can tao day khoa moi , va loi aes khong ban 
    aes_start <= need_block and not aes_busy;

    process(clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                counter    <= unsigned(AES_IV);
                bytes_left <= 0;
                need_block <= '1';                 

            else
            --khoi dieu khien bo dem counter
                if aes_start = '1' then
                    need_block <= '0';
                    counter    <= counter + 1;    
                end if;
             -- nhan va luu aes enc tinh xong de su dung dan 
                if aes_done = '1' then
                    keystream  <= aes_out;         
                    bytes_left <= 16;
             -- lay tung byte khoa ra dung va yeu cau tao day khoa moi
                elsif next_key = '1' and bytes_left > 0 then-- neu byte khoa hien tai da dung va van con byte khoa hop le
                    keystream  <= keystream(119 downto 0) & x"00";  --bo byte dau tien , dich cac bit con lai qua trai va them 8bit 0
                    bytes_left <= bytes_left - 1;
                    if bytes_left = 1 then
                        need_block <= '1';         
                    end if;
                end if;
            end if;
        end if;
    end process;

    key   <= keystream(127 downto 120);           
    ready <= '1' when bytes_left > 0 else '0';

end architecture rtl;
