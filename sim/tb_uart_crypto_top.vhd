library ieee;
use ieee.std_logic_1164.all;

entity tb_uart_crypto_top is
end entity;

architecture sim of tb_uart_crypto_top is

    constant T_BIT : time := 8680 ns;

    type byte_array is array (0 to 6)
        of std_logic_vector(7 downto 0);

    -- Du lieu gui: ABHELLO
    constant CHU : byte_array :=
        (x"41", x"42", x"48", x"45", x"4C", x"4C", x"4F");

    -- Ket qua mong doi
    constant KQ : byte_array :=
        (x"41", x"42", x"A4", x"C9", x"93", x"3F", x"D7");

    signal clk, rst_n, sw_encrypt : std_logic := '0';
    signal uart_rx : std_logic := '1';
    signal uart_tx : std_logic;

    signal byte_gui, byte_nhan, dap_an :
        std_logic_vector(7 downto 0) := x"00";

    signal xong : boolean := false;

begin

    clk <= not clk after 5 ns when not xong;

    -- Ket noi mach can kiem tra
    dut : entity work.uart_crypto_top
        port map (
            clk          => clk,
            rst_n        => rst_n,
            uart_rx      => uart_rx,
            uart_tx      => uart_tx,
            sw_encrypt   => sw_encrypt,
            led_mode     => open,
            led_activity => open
        );

    process
        variable b : std_logic_vector(7 downto 0);
    begin
        wait for 1 us;
        rst_n <= '1';
        wait for 5 * T_BIT;

        for n in 0 to 6 loop

            -- Bat ma hoa tu ky tu H
            if n = 2 then
                sw_encrypt <= '1';
            end if;

            byte_gui  <= CHU(n);
            dap_an    <= KQ(n);
            byte_nhan <= x"00";

            -- Gui 1 byte xuong FPGA
            uart_rx <= '0';
            wait for T_BIT;

            for i in 0 to 7 loop
                uart_rx <= CHU(n)(i);
                wait for T_BIT;
            end loop;

            uart_rx <= '1';

            -- Nhan 1 byte FPGA tra ve
            wait until uart_tx = '0' for 5 * T_BIT;
            wait for T_BIT / 2;

            for i in 0 to 7 loop
                wait for T_BIT;
                b(i) := uart_tx;
            end loop;

            wait for T_BIT;
            byte_nhan <= b;

            wait for 8 * T_BIT;

        end loop;

        xong <= true;
        wait;

    end process;

end architecture;