## =============================================================================
## arty_a7_35t.xdc  -  Gán chân cho uart_crypto_top trên kit Digilent Arty A7-35T
## (cùng các chân E3, C2, A9, D10 như project UART trên GitHub của em)
## =============================================================================

## Clock 100 MHz
set_property -dict { PACKAGE_PIN E3  IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -name sys_clk -period 10.000 -waveform {0 5} [get_ports clk]

## Nút RESET màu đỏ (ck_rst) - bình thường = 1, bấm = 0
set_property -dict { PACKAGE_PIN C2  IOSTANDARD LVCMOS33 } [get_ports rst_n]

## USB-UART (chip FTDI trên kit)
set_property -dict { PACKAGE_PIN A9  IOSTANDARD LVCMOS33 } [get_ports uart_rx]   ;# PC -> FPGA
set_property -dict { PACKAGE_PIN D10 IOSTANDARD LVCMOS33 } [get_ports uart_tx]   ;# FPGA -> PC

## Công tắc SW0: bật = mã hoá, tắt = loopback
set_property -dict { PACKAGE_PIN A8  IOSTANDARD LVCMOS33 } [get_ports sw_encrypt]

## LED
set_property -dict { PACKAGE_PIN H5  IOSTANDARD LVCMOS33 } [get_ports led_mode]      ;# LD4
set_property -dict { PACKAGE_PIN J5  IOSTANDARD LVCMOS33 } [get_ports led_activity]  ;# LD5

## Cấu hình chung của kit
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
