## =====================================================================
##  7. Timer with Switch & LED  (Zybo Z7-20)
##  사용법 : vivado -mode batch -source create_project.tcl
##  결과   : zybo_timer/design_1_wrapper.xsa  (비트스트림 포함)
##
##  Block Design
##    ZYNQ7 PS  --M_AXI_GP0-->  AXI Interconnect --> axi_gpio_0  (CH1 sw 입력, CH2 led 출력)
##                                               --> axi_timer_0 (interrupt)
##    axi_timer_0/interrupt  -->  processing_system7_0/IRQ_F2P[0]  (GIC ID 61)
## =====================================================================
set script_dir [file normalize [file dirname [info script]]]
set proj_name  zybo_timer
set proj_dir   $script_dir/$proj_name

create_project $proj_name $proj_dir -part xc7z020clg400-1 -force

## Digilent board file (설치되어 있으면 사용)
set bp [lindex [lsort [get_board_parts -quiet *zybo-z7-20*]] end]
if {$bp ne ""} {
    set_property board_part $bp [current_project]
} else {
    puts "WARNING: Zybo Z7-20 board file이 없습니다. PS 프리셋(DDR, MIO)이 적용되지 않습니다."
}

create_bd_design design_1

## ---------- ZYNQ7 Processing System ----------
create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 processing_system7_0
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
    -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Disable" Slave "Disable"} \
    [get_bd_cells processing_system7_0]

## FCLK_CLK0 = 50 MHz (Board Preset 기본값, FCLK_CLK0만 활성화)
## PL→PS 인터럽트(IRQ_F2P) 켜기
set_property -dict [list \
    CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {50} \
    CONFIG.PCW_USE_M_AXI_GP0 {1} \
    CONFIG.PCW_USE_FABRIC_INTERRUPT {1} \
    CONFIG.PCW_IRQ_F2P_INTR {1} \
] [get_bd_cells processing_system7_0]

## ---------- AXI GPIO : CH1 sw(입력 4bit), CH2 led(출력 4bit) ----------
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 axi_gpio_0
set_property -dict [list \
    CONFIG.C_GPIO_WIDTH {4}  CONFIG.C_ALL_INPUTS {1} \
    CONFIG.C_IS_DUAL {1} \
    CONFIG.C_GPIO2_WIDTH {4} CONFIG.C_ALL_OUTPUTS_2 {1} \
] [get_bd_cells axi_gpio_0]

## ---------- AXI Timer : 기본 설정 (32bit, 타이머 2개) ----------
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_timer:2.0 axi_timer_0

## ---------- AXI 버스 연결 (Connection Automation) ----------
apply_bd_automation -rule xilinx.com:bd_rule:axi4 \
    -config {Master "/processing_system7_0/M_AXI_GP0" intc_ip "New AXI Interconnect" Clk_xbar "Auto" Clk_master "Auto" Clk_slave "Auto"} \
    [get_bd_intf_pins axi_gpio_0/S_AXI]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 \
    -config {Master "/processing_system7_0/M_AXI_GP0" intc_ip "Auto" Clk_xbar "Auto" Clk_master "Auto" Clk_slave "Auto"} \
    [get_bd_intf_pins axi_timer_0/S_AXI]

## ---------- 외부 포트 sw, led ----------
create_bd_intf_port -mode Master -vlnv xilinx.com:interface:gpio_rtl:1.0 sw
create_bd_intf_port -mode Master -vlnv xilinx.com:interface:gpio_rtl:1.0 led
connect_bd_intf_net [get_bd_intf_ports sw]  [get_bd_intf_pins axi_gpio_0/GPIO]
connect_bd_intf_net [get_bd_intf_ports led] [get_bd_intf_pins axi_gpio_0/GPIO2]

## ---------- 인터럽트 : AXI Timer → IRQ_F2P[0] ----------
connect_bd_net [get_bd_pins axi_timer_0/interrupt] [get_bd_pins processing_system7_0/IRQ_F2P]

## ---------- 주소, 검증, 저장 ----------
assign_bd_address
validate_bd_design
save_bd_design

## ---------- HDL Wrapper, XDC ----------
set wrapper [make_wrapper -files [get_files design_1.bd] -top]
add_files -norecurse $wrapper
set_property top design_1_wrapper [current_fileset]
add_files -fileset constrs_1 -norecurse $script_dir/timer_led.xdc

## ---------- Bitstream → XSA ----------
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
write_hw_platform -fixed -include_bit -force -file $proj_dir/design_1_wrapper.xsa
puts "DONE : $proj_dir/design_1_wrapper.xsa"
