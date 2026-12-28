
library ieee;
use ieee.std_logic_1164.all;

entity uart_tx is
    generic (
        CLKS_PER_BIT : integer := 868          -- = 100 MHz / 115200 baud
    );
    port (
        clk      : in  std_logic;
        rst_n    : in  std_logic;              
        tx_start : in  std_logic;         -- =1 la lênh gui di    
        tx_data  : in  std_logic_vector(7 downto 0);
        tx       : out std_logic;              --dây gui v? pc 
        tx_busy  : out std_logic              --= 1 là "?ang bân send"
    );
end entity uart_tx;

architecture rtl of uart_tx is
    type state_t is (IDLE, START, DATA, STOP);
    signal state     : state_t := IDLE;

    signal clk_count : integer range 0 to CLKS_PER_BIT - 1 := 0;
    signal bit_index : integer range 0 to 7 := 0;
    signal data_reg  : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_reg    : std_logic := '1';  -- gia tri ?ang ?at ra dây    
begin

    fsm_proc : process(clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                state     <= IDLE;
                clk_count <= 0;
                bit_index <= 0;
                tx_reg    <= '1';
            else
                case state is

                    when IDLE =>               -- Ä‘Æ°á»?ng truyá»?n nghá»‰, chá»? lá»‡nh gá»­i
                        tx_reg    <= '1';
                        clk_count <= 0;
                        bit_index <= 0;
                        if tx_start = '1' then
                            data_reg <= tx_data;   
                            state    <= START;
                        end if;

                    when START =>             
                        tx_reg <= '0';
                        if clk_count = CLKS_PER_BIT - 1 then
                            clk_count <= 0;
                            state     <= DATA;
                        else
                            clk_count <= clk_count + 1;
                        end if;

                    when DATA =>               
                        tx_reg <= data_reg(bit_index);
                        if clk_count = CLKS_PER_BIT - 1 then
                            clk_count <= 0;
                            if bit_index = 7 then
                                bit_index <= 0;
                                state     <= STOP;
                            else
                                bit_index <= bit_index + 1;
                            end if;
                        else
                            clk_count <= clk_count + 1;
                        end if;

                    when STOP =>          
                        tx_reg <= '1';
                        if clk_count = CLKS_PER_BIT - 1 then
                            clk_count <= 0;
                            state     <= IDLE;
                        else
                            clk_count <= clk_count + 1;
                        end if;

                end case;
            end if;
        end if;
    end process;

    tx      <= tx_reg;
    tx_busy <= '0' when state = IDLE else '1';

end architecture rtl;
