set global_clk_period  0.5
set spi_clk_period    40.0
set mem_clk_period     5.0

create_clock -name clk      -period $global_clk_period [get_ports clk];      # 2 GHz
create_clock -name spi_sclk -period $spi_clk_period    [get_ports spi_sclk]; # 25 MHz
create_clock -name mem_clk  -period $mem_clk_period    [get_ports mem_clk];  # 200 MHz

# Modela a saída do PLL com divisor /1
create_generated_clock -name sys_clk -source [get_pins u_minisoc_pll_mock/clk_in] -divide_by 1 [get_pins u_minisoc_pll_mock/clk_out]

# 1% de incerteza para os três clocks
set_clock_uncertainty -setup [expr {0.01 * $global_clk_period}] [get_clocks {clk sys_clk}]
set_clock_uncertainty -setup [expr {0.01 * $spi_clk_period}]    [get_clocks spi_sclk]
set_clock_uncertainty -setup [expr {0.01 * $mem_clk_period}]    [get_clocks mem_clk]


set_clock_groups -asynchronous -group [get_clocks {clk sys_clk}] -group [get_clocks spi_sclk] -group [get_clocks mem_clk]

set_false_path -from [get_ports rst_n]

# -------------------------------------------------------------------------
# Atrasos de entrada e saída - orçamento provisório: 3.5 ns para o caminho interno da memória
# -------------------------------------------------------------------------
set MEM_INPUTS [get_ports {mem_i_addr* mem_i_data* mem_i_wr_en}]
set INPUT_PORTS [get_ports {rst_n spi_cs_n spi_mosi mem_i_addr* mem_i_data* mem_i_wr_en}]
set OUTPUT_PORTS [all_outputs]

# No modo SPI 0, o mestre atualiza MOSI na borda de descida.
set_input_delay 0.0 -max -clock [get_clocks spi_sclk] -clock_fall [get_ports spi_mosi]
set_input_delay 0.0 -max -clock [get_clocks spi_sclk] [get_ports spi_cs_n]

set_output_delay 0.0 -max -clock [get_clocks spi_sclk] [get_ports spi_miso]

set_input_delay 0.0 -max -clock [get_clocks mem_clk] $MEM_INPUTS
set_output_delay 0.0 -max -clock [get_clocks mem_clk] [get_ports mem_o_data*]

# -------------------------------------------------------------------------
# Driving cell e load
# -------------------------------------------------------------------------
#set_driving_cell -lib_cell NBUFFX2_RVT $INPUT_PORTS
#set_load 0.05 $OUTPUT_PORTS; # 0.05 fF por saída na SAED32


