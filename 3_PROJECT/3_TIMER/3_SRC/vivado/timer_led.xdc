## 7. Timer with Switch & LED  (Zybo Z7-20)
## 외부 포트 sw(입력), led(출력)를 보드의 SW0~SW3, LD0~LD3 핀에 연결
## AXI Timer 인터럽트는 PL 내부 연결이라 XDC가 필요 없음

## Switches  SW0 ~ SW3  →  AXI GPIO CH1
set_property -dict { PACKAGE_PIN G15 IOSTANDARD LVCMOS33 } [get_ports { sw_tri_i[0] }]    ;# SW0
set_property -dict { PACKAGE_PIN P15 IOSTANDARD LVCMOS33 } [get_ports { sw_tri_i[1] }]    ;# SW1
set_property -dict { PACKAGE_PIN W13 IOSTANDARD LVCMOS33 } [get_ports { sw_tri_i[2] }]    ;# SW2
set_property -dict { PACKAGE_PIN T16 IOSTANDARD LVCMOS33 } [get_ports { sw_tri_i[3] }]    ;# SW3

## LEDs  LD0 ~ LD3  ←  AXI GPIO CH2
set_property -dict { PACKAGE_PIN M14 IOSTANDARD LVCMOS33 } [get_ports { led_tri_o[0] }]   ;# LD0
set_property -dict { PACKAGE_PIN M15 IOSTANDARD LVCMOS33 } [get_ports { led_tri_o[1] }]   ;# LD1
set_property -dict { PACKAGE_PIN G14 IOSTANDARD LVCMOS33 } [get_ports { led_tri_o[2] }]   ;# LD2
set_property -dict { PACKAGE_PIN D18 IOSTANDARD LVCMOS33 } [get_ports { led_tri_o[3] }]   ;# LD3
