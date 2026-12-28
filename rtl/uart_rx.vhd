
library ieee;
use ieee.std_logic_1164.all;

entity uart_rx is
    generic (
        CLKS_PER_BIT : integer := 868          -- = 100 MHz / 115200 baud
    );
    port (
        clk      : in  std_logic;
        rst_n    : in  std_logic;              
        rx       : in  std_logic;-- truyen noi tiep , nhan tung bit data              
        rx_data  : out std_logic_vector(7 downto 0);  
        rx_valid : out std_logic    -- len 1 bao co byte new           
    );
end entity uart_rx;

architecture rtl of uart_rx is
    type state_t is (IDLE, START, DATA, STOP);-- tao 1 kieu du lieu moi
    signal state     : state_t := IDLE; 

    signal rx_sync1  : std_logic := '1';  --2 khoi ff cho rx di qua    
    signal rx_sync2  : std_logic := '1';     

    signal clk_count : integer range 0 to CLKS_PER_BIT - 1 := 0; -- bo dem xung nhip chay tu 0-687
    signal bit_index : integer range 0 to 7 := 0;      --so thu tu cua bit dang doc          
    signal shift_reg : std_logic_vector(7 downto 0) := (others => '0'); -- 8 ô ?ê cât 8 bit , 8 ô ban ?âu =0
    begin
    
       --khoi 2 : dong bo tin hieu in put cho on dinh 
        sync_proc : process(clk)
        begin
            if rising_edge(clk) then 
                rx_sync1 <= rx;
                rx_sync2 <= rx_sync1;
            end if;
        end process;
    
--khoi3 : read 1 byte
    fsm_proc : process(clk)
    begin
        if rising_edge(clk) then
            rx_valid <= '0';                  
            if rst_n = '0' then
                state     <= IDLE;
                clk_count <= 0;
                bit_index <= 0;
            else
                case state is
                    when IDLE =>               
                        clk_count <= 0;
                        bit_index <= 0;
                        if rx_sync2 = '0' then
                            state <= START;
                        end if;

                    when START =>             
                        if clk_count = CLKS_PER_BIT / 2 - 1 then -- ??m ?? n?a bit r?i
                            clk_count <= 0; -- xoá b? ??m
                            if rx_sync2 = '0' then
                                state <= DATA;  
                            else
                                state <= IDLE;  
                            end if;
                        else
                            clk_count <= clk_count + 1;
                        end if;

                    when DATA =>               
                        if clk_count = CLKS_PER_BIT - 1 then
                            clk_count <= 0;
                            shift_reg(bit_index) <= rx_sync2;    -- ??c dây, -- c?t giá tr? c?a dây vào shift_reg, ô s? bit_index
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
                        if clk_count = CLKS_PER_BIT - 1 then
                            clk_count <= 0;
                            state     <= IDLE;
                            if rx_sync2 = '1' then
                                rx_valid <= '1';  
                            end if;               
                        else
                            clk_count <= clk_count + 1;
                        end if;

                end case;
            end if;
        end if;
    end process;

    rx_data <= shift_reg;

end architecture rtl;
