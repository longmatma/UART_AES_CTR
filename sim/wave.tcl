# wave.tcl - Vivado tu chay file nay khi bam Run Behavioral Simulation
# Cac dong song da co san trong tb_uart_crypto_top_behav.wcfg.
# Chi them song khi cua so con trong, de khong bi lap dong.

set so_song 0
catch { set so_song [llength [get_waves -quiet *]] }

if {$so_song == 0} {
    if {[catch {add_wave /tb_uart_crypto_top/sw_encrypt}]} {
        # Dang mo phong tb_aes128_enc
        add_wave /
    } else {
        add_wave /tb_uart_crypto_top/uart_rx
        add_wave -radix hex /tb_uart_crypto_top/byte_gui
        add_wave -radix hex /tb_uart_crypto_top/byte_khoa
        add_wave -radix hex /tb_uart_crypto_top/dap_an
        add_wave /tb_uart_crypto_top/uart_tx
        add_wave -radix hex /tb_uart_crypto_top/byte_nhan
        add_wave /tb_uart_crypto_top/so_loi
    }
}

run all
