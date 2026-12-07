set ::env(DESIGN_NAME) counter_uart_tick
set ::env(VERILOG_FILES) "$::env(DESIGN_DIR)/src/counter_uart_tick.v"
set ::env(CLOCK_PORT) "clk"
set ::env(CLOCK_PERIOD) "3.6"
set ::env(FP_CORE_UTIL) 40
set ::env(PL_TARGET_DENSITY) 0.5
set ::env(SYNTH_STRATEGY) "AREA 0"
set ::env(QUIT_ON_TIMING_VIOLATIONS) 0
set ::env(RUN_KLAYOUT) 0