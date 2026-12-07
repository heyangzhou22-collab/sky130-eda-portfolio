set ::env(DESIGN_NAME) counter_uart
set ::env(VERILOG_FILES) "$::env(DESIGN_DIR)/src/counter_uart.v"
set ::env(CLOCK_PORT) "clk"
set ::env(CLOCK_PERIOD) "10"
set ::env(FP_CORE_UTIL) 40
set ::env(PL_TARGET_DENSITY) 0.5
set ::env(SYNTH_STRATEGY) "AREA 0"
set ::env(RUN_KLAYOUT) 1
