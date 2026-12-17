// Constraints de timing - Sipeed Tang Nano 9K (Oscilador 27 MHz)
create_clock -name clk -period 37.037 -waveform {0 18.518} [get_ports {clk}]
