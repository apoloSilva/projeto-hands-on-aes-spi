# ==========================================
# Diretórios
# ==========================================
RTL_DIR    := rtl
TB_DIR     := sim
SYNTH_DIR  := synth
FORMAL_DIR := fm
SIM_OUT := build/sim

DW_SIM_DIR := /Tools/synopsys/syn/X-2025.06-SP2/dw/sim_ver

GATE_OUT := build/gate

# ==========================================
# Arquivos
# ==========================================
RTL_FILES := \
    $(RTL_DIR)/minisoc_pkg.sv \
    $(RTL_DIR)/minisoc_mem/minisoc_memory.sv $(RTL_DIR)/minisoc_pll/minisoc_pll_mock.sv \
    $(RTL_DIR)/minisoc_spi/minisoc_spi.sv \
    $(RTL_DIR)/minisoc_aes/minisoc_aes_sbox.sv $(RTL_DIR)/minisoc_aes/minisoc_aes_sub_bytes.sv \
    $(RTL_DIR)/minisoc_aes/minisoc_aes_shift_rows.sv $(RTL_DIR)/minisoc_aes/minisoc_aes_key_exp.sv \
    $(RTL_DIR)/minisoc_aes/minisoc_aes_mix_columns.sv $(RTL_DIR)/minisoc_aes/minisoc_aes_add_round_key.sv $(RTL_DIR)/minisoc_aes/minisoc_aes_dp.sv \
    $(RTL_DIR)/minisoc_aes/minisoc_aes_top.sv $(RTL_DIR)/minisoc_top.sv

TB_FILES := $(TB_DIR)/spi_master.sv $(TB_DIR)/clock_gen.sv $(TB_DIR)/minisoc_top_tb.sv

$(SIM_OUT):
	mkdir -p "$@"

# ==========================================
# Módulos de topo
# ==========================================
RTL_TOP := minisoc_top
TB_TOP  := minisoc_top_tb
GATE_NETLIST := $(SYNTH_DIR)/$(RTL_TOP)_syn.v



# Arquivo de formas de onda gerado pelo testbench
WAVE_FILE := waves.fsdb

TIMESCALE ?= 1ns/1ps

# ==========================================
# Flags das ferramentas comerciais
# ==========================================
VLOGAN_FLAGS = -full64 -sverilog -kdb +lint=all +define+FSDB +incdir+$(abspath $(TB_DIR)) -y $(DW_SIM_DIR) +libext+.v
VCS_FLAGS = -full64 -timescale=$(TIMESCALE) -debug_access+all -kdb

# ==========================================
# Verificação de sintaxe
# ==========================================
#syntax:
#    vlogan $(VLOGAN_FLAGS) $(RTL_FILES) $(MODEL_FILES) $(TB_FILES)

syntax: | $(SIM_OUT)
	cd "$(SIM_OUT)" && vlogan $(VLOGAN_FLAGS) $(abspath $(RTL_FILES) $(MODEL_FILES) $(TB_FILES))

# ==========================================
# Compilação / Elaboração
# ==========================================
#compile: syntax
#    vcs $(VCS_FLAGS) -top $(TB_TOP)

compile: syntax
	cd "$(SIM_OUT)" && vcs $(VCS_FLAGS) -top $(TB_TOP)

# ==========================================
# Simulação
# ==========================================
#run: compile
#    ./simv

run: compile
	cd "$(SIM_OUT)" && ./simv


# ==========================================
# Abrir waveform
# ==========================================
#wave:
#    verdi -ssf $(WAVE_FILE) &

wave:
	cd "$(SIM_OUT)" && verdi -ssf "$(WAVE_FILE)"

# ==========================================
# Síntese (não implementado)
# ==========================================
synth: clean_synth
	CLK_PERIOD=0.5 dc_shell -f $(SYNTH_DIR)/synth.tcl



# ==========================================
# Verificação formal usando formality  (não implementado)
# ==========================================
gen_fm:
	fm_mk_script $(SYNTH_DIR)/reports/default.svf -output $(FORMAL_DIR)/formality_auto.tcl

fm_run: clean_fm
	fm_shell -f $(FORMAL_DIR)/formality.tcl | tee -i $(FORMAL_DIR)/reports/formality.log
#    fm_shell -f $(FORMAL_DIR)/formality_auto.tcl | tee -i $(FORMAL_DIR)/reports/formality_auto.log

rungui:
	fm_shell -gui

# ==========================================
# Limpeza da simulação
# ==========================================
clean_sim:
	rm -rf csrc simv* obj_dir *.daidir novas* AN.DB ucli.key verdi* DVEfiles .vlogan* *.fsdb \
	    *.fst *.vcd *.log *.out *.fls *.gz *.fdb_latexmk *.aux
	rm -rf -- "$(SIM_OUT)"

# ==========================================
# Limpeza da síntese
# ==========================================
clean_synth:
	rm -rf ./alib-52 ./default.svf $(SYNTH_DIR)/reports/default.svf ./work*

	# Remove relatórios e arquivos intermediários antigos de síntese.
	find "$(SYNTH_DIR)" -type f \( \
	    -name "*.log" -o -name "*.db" -o -name "*.rpt" -o \
	    -name "*.ddc" -o -name "*.v" \
	\) -delete

# ==========================================
# Limpeza da verificação formal
# ==========================================
clean_fm:
	rm -f *.log *.conf ; rm -rf default.svf formality_svf FM_INFO sysProgressPLog post_verify.fss

	# Remove relatórios e arquivos intermediários antigos da verificação formal.
	find $(FORMAL_DIR) -type f \( \
	    -name "*.log" -o \
	    -name "*.rpt" \
	\) -delete

# ==========================================
# Limpeza total
# ==========================================
clean: clean_sim clean_synth clean_fm

.PHONY: syntax compile run run_gate wave synth clean clean_sim clean_synth gen_fm fm_run rungui clean_fm
