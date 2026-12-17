# Synopsys Design Constraints para o MiniSoC AES

# -------------------------------------------------------------------------
# Verificação do período de clock
# -------------------------------------------------------------------------
# A variável deve ter sido definida pelo script synth.tcl.
if {![info exists ::CLK_PERIOD] || $::CLK_PERIOD eq ""} {
    error "CLK_PERIOD não foi definido antes da leitura do arquivo minisoc_top.sdc."
}

puts "INFO: minisoc_top.sdc - CLK_PERIOD = $::CLK_PERIOD ns"

create_clock -name clk -period $::CLK_PERIOD [get_ports clk]; # 2 GHz
create_clock -name spi_sclk -period 40.0 [get_ports spi_sclk]; # 25 MHz
create_clock -name mem_clk -period 5.0 [get_ports mem_clk];    # 200 MHz

# mem_sel_aes = SYSTEM_CONTROL[0]: memória sob controle do AES.
set_case_analysis 1 [get_pins {u_minisoc_spi/system_control[0]}]

# Força o divisor /1 do PLL para a síntese inicial
create_generated_clock -name sys_clk -source [get_pins u_minisoc_pll_mock/clk_in] -divide_by 1 [get_pins u_minisoc_pll_mock/clk_out]

set_clock_uncertainty 0.05 [get_clocks {clk}]; # 10% de 0.5 ns
set_clock_uncertainty 4    [get_clocks {sys_clk spi_sclk mem_clk}]; # 10% de 40 ns
set_clock_uncertainty 0.5  [get_clocks {mem_clk}]; # 10% de 5 ns

set_clock_groups -asynchronous -group [get_clocks {clk sys_clk}] -group [get_clocks spi_sclk] -group [get_clocks mem_clk]

set_false_path -from [get_ports rst_n]

# -------------------------------------------------------------------------
# Atrasos de entrada e saída - orçamento provisório
# -------------------------------------------------------------------------
set MEM_INPUTS [get_ports {mem_i_addr* mem_i_data* mem_i_wr_en}]
set INPUT_PORTS [get_ports {rst_n spi_cs_n spi_mosi mem_i_addr* mem_i_data* mem_i_wr_en}]
set OUTPUT_PORTS [all_outputs]

# No modo SPI 0, o mestre atualiza MOSI na borda de descida.
set_input_delay 3.0 -max -clock [get_clocks spi_sclk] -clock_fall [get_ports spi_mosi]
set_input_delay 3.0 -max -clock [get_clocks spi_sclk] [get_ports spi_cs_n]

set_output_delay 3.0 -max -clock [get_clocks spi_sclk] [get_ports spi_miso]

set_input_delay 3.0 -max -clock [get_clocks mem_clk] $MEM_INPUTS
set_output_delay 3.0 -max -clock [get_clocks mem_clk] [get_ports mem_o_data*]

# -------------------------------------------------------------------------
# Driving cell e load
# -------------------------------------------------------------------------
set_driving_cell -lib_cell NBUFFX2_RVT $INPUT_PORTS
set_load 0.05 $OUTPUT_PORTS; # 50pF por saída



