// The clocks, all made from the Pocket's 74.25 MHz and in step with one another. The memory chip's own clock comes DRAM_PHASE picoseconds after ours:
// the commands must have settled at the chip when it looks, and its answers must have settled at our pins when we look (pocket/pocket.sdc has the numbers).
// The narrow place is the answers: on a slow chip they come late, on a fast one they are gone early, and between the two only 0.70 ns are left. The phase shares them out,
// in steps of 0.28 ns: 0.40 against too late, 0.30 against gone too early. The commands have more. The two clocks travel over lines of their own across the chip, and which
// ones, Quartus chose anew in every build: that alone moved half a nanosecond from one side to the other. So pocket/build.sh nails them to two lines.
module clocks #(parameter DRAM_PHASE = "4489 ps") (input clk_in, output clk, output fast, output dram, output video, output video_90, output locked);
  wire dram_inside;
  altera_pll #(.fractional_vco_multiplier("false"), .reference_clock_frequency("74.25 MHz"), .operation_mode("normal"), .number_of_clocks(5),
    .output_clock_frequency0("111.375 MHz"), .phase_shift0("0 ps"),       .duty_cycle0(50),
    .output_clock_frequency1("111.375 MHz"), .phase_shift1(DRAM_PHASE),   .duty_cycle1(50),
    .output_clock_frequency2("74.25 MHz"), .phase_shift2("0 ps"),       .duty_cycle2(50),
    .output_clock_frequency3("37.125 MHz"), .phase_shift3("0 ps"),      .duty_cycle3(50),
    .output_clock_frequency4("37.125 MHz"), .phase_shift4("6734 ps"),   .duty_cycle4(50),
    .pll_type("General"), .pll_subtype("General"))
  pll (.rst(1'b0), .refclk(clk_in), .outclk({video_90, video, clk, dram_inside, fast}), .locked(locked), .fboutclk(), .fbclk(1'b0));
  // the clock goes out through the same kind of register as the commands, so both leave the chip equally late
  altddio_out #(.width(1), .intended_device_family("Cyclone V"), .oe_reg("UNREGISTERED"), .extend_oe_disable("OFF"), .lpm_type("altddio_out"))
  out (.datain_h(1'b1), .datain_l(1'b0), .outclock(dram_inside), .dataout(dram), .aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0), .oe_out());
endmodule
