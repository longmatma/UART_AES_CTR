-- Testbench: dong vai may tinh
-- Moi chu lam 3 buoc: gui xuong mach -> nhan ve -> so voi dap an
library ieee;
use ieee.std_logic_1164.all;

entity tb_uart_crypto_top is
end entity;

architecture sim of tb_uart_crypto_top is
    constant T_BIT : time := 8680 ns;                -- thoi gian 1 bit UART

    type byte_array is array (0 to 6) of std_logic_vector(7 downto 0);
    --                             A      B      H      E      L      L      O
    constant CHU  : byte_array := (x"41", x"42", x"48", x"45", x"4C", x"4C", x"4F");
    -- AB khong ma hoa nen khoa = 00. HELLO dung 5 byte dau cua day khoa (tai lieu NIST)
    constant KHOA : byte_array := (x"00", x"00", x"EC", x"8C", x"DF", x"73", x"98");

    signal clk        : std_logic := '0';
    signal rst_n      : std_logic := '0';
    signal sw_encrypt : std_logic := '0';            -- 0: gui tra nguyen, 1: ma hoa
    signal uart_rx    : std_logic := '1';            -- day may tinh gui xuong mach
    signal uart_tx    : std_logic;                   -- day mach gui ve may tinh

    signal byte_gui   : std_logic_vector(7 downto 0) := x"00";   -- chu gui di
    signal byte_khoa  : std_logic_vector(7 downto 0) := x"00";   -- byte khoa cua chu do
    signal dap_an     : std_logic_vector(7 downto 0) := x"00";   -- ket qua dung
    signal byte_nhan  : std_logic_vector(7 downto 0) := x"00";   -- mach tra ve, 00 = chua co
    signal so_loi     : integer := 0;                -- so byte sai
    signal xong       : boolean := false;
begin

    clk    <= not clk after 5 ns when not xong;      -- xung nhip 100 MHz
    dap_an <= byte_gui xor byte_khoa;                -- dap an = chu XOR khoa

    dut : entity work.uart_crypto_top                -- mach can thu
        port map (clk => clk, rst_n => rst_n, uart_rx => uart_rx, uart_tx => uart_tx,
                  sw_encrypt => sw_encrypt, led_mode => open, led_activity => open);

    process
        variable b : std_logic_vector(7 downto 0);
    begin
        wait for 1 us;
        rst_n <= '1';                                -- tha nut RESET
        wait for 5 * T_BIT;

        for n in 0 to 6 loop
            if n = 2 then
                sw_encrypt <= '1';                   -- tu chu H thi bat ma hoa
            end if;

            -- Buoc 1: gui 1 byte xuong mach
            byte_gui  <= CHU(n);
            byte_khoa <= KHOA(n);
            byte_nhan <= x"00";
            uart_rx   <= '0';                        -- bit bat dau
            wait for T_BIT;
            for i in 0 to 7 loop                     -- 8 bit, bit thap di truoc
                uart_rx <= CHU(n)(i);
                wait for T_BIT;
            end loop;
            uart_rx <= '1';                          -- bit ket thuc

            -- Buoc 2: nhan 1 byte mach gui ve
            wait until uart_tx = '0' for 5 * T_BIT;  -- cho bit bat dau
            wait for T_BIT / 2;                      -- toi giua bit bat dau
            for i in 0 to 7 loop
                wait for T_BIT;                      -- toi giua tung bit
                b(i) := uart_tx;
            end loop;
            wait for T_BIT;                          -- toi giua bit ket thuc
            byte_nhan <= b;

            -- Buoc 3: so voi dap an
            if b /= dap_an then
                so_loi <= so_loi + 1;
                report "Sai o byte thu " & integer'image(n + 1) severity error;
            end if;
            wait for 8 * T_BIT;                      -- nghi mot chut cho de nhin
        end loop;

        if so_loi = 0 then
            report "KET QUA: DUNG CA 7 BYTE";
        else
            report "KET QUA: SAI " & integer'image(so_loi) & " BYTE" severity error;
        end if;
        xong <= true;
        wait;
    end process;

end architecture;
