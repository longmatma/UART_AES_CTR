
library ieee;
use ieee.std_logic_1164.all;

entity fifo is
    generic (
        DEPTH : integer := 16                 
    );
    port (
        clk   : in  std_logic;
        rst_n : in  std_logic;
        wr_en : in  std_logic;       -- =1 la lenh ghi vao         
        din   : in  std_logic_vector(7 downto 0); -- byte cân ghi vao
        rd_en : in  std_logic;       -- =1 la lênh lây ra          
        dout  : out std_logic_vector(7 downto 0);-- byte c? nhât , ?ang ch? ra
        empty : out std_logic; -- bao rông
        full  : out std_logic -- bao ?ây
    );
end entity fifo;

architecture rtl of fifo is                 
    type mem_t is array (0 to DEPTH - 1)     --  dãy ô ?ánh s? 0 ??n 15
         of std_logic_vector(7 downto 0);    -- m?i ô ch?a 8 bit
    signal mem    : mem_t := (others => (others => '0'));   -- 16 ô, ban ??u toàn s? 0
    signal wr_ptr : integer range 0 to DEPTH - 1 := 0;      -- ô s? ghi, 0 ??n 15
    signal rd_ptr : integer range 0 to DEPTH - 1 := 0;      -- ô s? l?y, 0 ??n 15
    signal count  : integer range 0 to DEPTH := 0;          -- s? byte ?ang ch?a, 0 ??n 16
begin

    process(clk)
        variable do_write : boolean;
        variable do_read  : boolean;
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                wr_ptr <= 0;
                rd_ptr <= 0;
                count  <= 0;
            else
            -- xem xem có duoc ghi va doc khong
                do_write := (wr_en = '1') and (count < DEPTH);  
                do_read  := (rd_en = '1') and (count > 0);      

if do_write then                               -- ???c ghi
    mem(wr_ptr) <= din;                        -- c?t byte din vào ô s? wr_ptr
    if wr_ptr = DEPTH - 1 then wr_ptr <= 0;    -- ?ang ? ô 15 thì quay v? ô 0
    else wr_ptr <= wr_ptr + 1; end if;         -- không thì sang ô k?
end if;

if do_read then                                -- ???c l?y
    if rd_ptr = DEPTH - 1 then rd_ptr <= 0;    -- ?ang ? ô 15 thì quay v? ô 0
    else rd_ptr <= rd_ptr + 1; end if;         -- không thì sang ô k?
end if;
-- c?p nh?t  sô byte ?ang ch?a
                if do_write and not do_read then
                    count <= count + 1;
                elsif do_read and not do_write then
                    count <= count - 1;
                end if;
            end if;
        end if;
    end process;

    dout  <= mem(rd_ptr);
    empty <= '1' when count = 0     else '0';
    full  <= '1' when count = DEPTH else '0';

end architecture rtl;
