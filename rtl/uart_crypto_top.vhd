
library ieee;
use ieee.std_logic_1164.all;

entity uart_crypto_top is
    generic (
        CLKS_PER_BIT : integer := 868;                          -- 100 MHz / 115200 baud
        AES_KEY      : std_logic_vector(127 downto 0) := x"2B7E151628AED2A6ABF7158809CF4F3C";
        AES_IV       : std_logic_vector(127 downto 0) := x"F0F1F2F3F4F5F6F7F8F9FAFBFCFDFEFF"
       
    );
    port (  
        clk          : in  std_logic;                  
        rst_n        : in  std_logic;                  
        uart_rx      : in  std_logic;                  -- PC -> FPGA
        uart_tx      : out std_logic;                  -- FPGA -> PC
        sw_encrypt   : in  std_logic;                  -- SW0
        led_mode     : out std_logic;                  -- LD4
        led_activity : out std_logic                   -- LD5
    );
end entity uart_crypto_top;

architecture rtl of uart_crypto_top is

    signal rx_data   : std_logic_vector(7 downto 0);
    signal rx_valid  : std_logic; -- =1 nhan 1 byte du lieu hop le

    signal key       : std_logic_vector(7 downto 0);   
    signal next_key  : std_logic;
    signal out_byte  : std_logic_vector(7 downto 0);-- chua ket qua  rx_data XOR key or rx_data


    signal fifo_dout  : std_logic_vector(7 downto 0);
    signal fifo_empty : std_logic; --=1 fifo khong con data
    signal tx_busy    : std_logic;--=1 uart dang phat du lieu
    signal tx_start   : std_logic;

    signal sw_sync1, sw_sync2 : std_logic := '0';
    signal activity           : std_logic := '0';
begin


    u_rx : entity work.uart_rx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (
            clk      => clk,
            rst_n    => rst_n,
            rx       => uart_rx,
            rx_data  => rx_data,
            rx_valid => rx_valid
        );


    u_aes_ctr : entity work.aes_ctr
        generic map (AES_KEY => AES_KEY, AES_IV => AES_IV)
        port map (
            clk      => clk,
            rst_n    => rst_n,
            next_key => next_key,
            key      => key,
            ready    => open
        );

    next_key <= rx_valid and sw_sync2;-- gan next_key  =1  khi nhan duoc 1 byte uart va dang ? che do aes
    --
    out_byte <= (rx_data xor key) when sw_sync2 = '1' else rx_data;

    u_fifo : entity work.fifo
        generic map (DEPTH => 16)
        port map (
            clk   => clk,
            rst_n => rst_n,
            wr_en => rx_valid,       
            din   => out_byte,
            rd_en => tx_start,       
            dout  => fifo_dout,
            empty => fifo_empty,
            full  => open            
        );

    tx_start <= '1' when fifo_empty = '0' and tx_busy = '0' else '0';

    u_tx : entity work.uart_tx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (
            clk      => clk,
            rst_n    => rst_n,
            tx_start => tx_start,
            tx_data  => fifo_dout,
            tx       => uart_tx,
            tx_busy  => tx_busy
        );

    process(clk)
    begin
        if rising_edge(clk) then
            sw_sync1 <= sw_encrypt;        
            sw_sync2 <= sw_sync1;

            if rst_n = '0' then
                activity <= '0';
            elsif rx_valid = '1' then
                activity <= not activity;    
            end if;
        end if;
    end process;

    led_mode     <= sw_sync2;
    led_activity <= activity;

end architecture rtl;
