`default_nettype none

module lfsr_tb ();
    localparam c_LFSR_BITS = 7; // to simulate quicker 
    int c_LFSR_PERIOD = (2**c_LFSR_BITS) - 1; // to simulate quicker 
    localparam c_WAIT_FOR_SIGNALS_TO_SETTLE = 1;

    logic tb_clock = 1'b0;
    always #5 tb_clock = ~tb_clock;
    logic tb_reset = 1'b1;

    logic tb_load_enable = 1'b0;
    logic tb_load_bit = 1'b0;
    logic tb_last_lfsr_bit;
    logic [c_LFSR_BITS-1:0] tb_expected_next_state;

    lfsr #(.c_LFSR_BITS(c_LFSR_BITS)) UUT (
        .i_clock(tb_clock),
        .i_reset(tb_reset),
        .i_load_enable(tb_load_enable),
        .i_load_bit(tb_load_bit),
        .o_last_lfsr_bit(tb_last_lfsr_bit)
    );

    function automatic [c_LFSR_BITS-1:0] get_next_state (input [c_LFSR_BITS-1:0] current_state);
        logic xor_gate;
        /* verilator lint_off SELRANGE */
        unique case (c_LFSR_BITS)
            7: xor_gate = current_state[6] ^ current_state[5];
            15: xor_gate = current_state[14] ^ current_state[13];
            23: xor_gate = current_state[22] ^ current_state[17];
            31: xor_gate = current_state[30] ^ current_state[27];
            default: xor_gate = 1'b0;   
        endcase
        /* verilator lint_on SELRANGE */
        return {current_state[c_LFSR_BITS-2:0], xor_gate};
    endfunction

    p_last_bit_sent_correctly: assert property (@(posedge tb_clock) UUT.lfsr_bits[c_LFSR_BITS-1] == tb_last_lfsr_bit) 
    else $error("%0t: LFSR did not send last bit correctly: expected %b, got %b", $time, UUT.lfsr_bits[c_LFSR_BITS-1], tb_last_lfsr_bit);

    initial begin
        assert (c_LFSR_BITS inside {7, 31}) else $error("Unsupported value of c_LFSR_BITS");

        $dumpfile("lfsr_tb.vcd");
        $dumpvars(0, lfsr_tb);
        // check reset (active-low!) to default seed value
        tb_reset <= 1'b0;
        @(posedge tb_clock);
        #c_WAIT_FOR_SIGNALS_TO_SETTLE;
        a_reset_to_default_seed: assert (UUT.lfsr_bits == UUT.c_LFSR_SEED) 
        else $error("%0t: LFSR was not seeded correctly upon reset: expected %b, got %b", $time, UUT.c_LFSR_SEED, UUT.lfsr_bits);
        tb_reset <= 1'b1;
        @(posedge tb_clock);

        // test bit loading
        tb_load_enable <= 1'b1;
        @(posedge tb_clock);
        tb_expected_next_state <= {UUT.lfsr_bits[c_LFSR_BITS-2:0], tb_load_bit};
        #c_WAIT_FOR_SIGNALS_TO_SETTLE;
        a_load_bit_to_lfsr: assert (UUT.lfsr_bits == tb_expected_next_state)
        else $error("%0t: LFSR bits do not match bits expected from contenating with loaded bit: expected %b, got %b",
        $time, UUT.lfsr_bits, tb_expected_next_state);
        @(posedge tb_clock);
        tb_load_enable <= 1'b0;
        @(posedge tb_clock);

        // check that output is based on XOR tap
        repeat(2*c_LFSR_BITS) begin
            @(posedge tb_clock);
            tb_expected_next_state <= get_next_state(UUT.lfsr_bits); 
            #c_WAIT_FOR_SIGNALS_TO_SETTLE;
            a_xor_appended_correctly: assert (tb_expected_next_state == UUT.lfsr_bits) 
            else $error("%0t: LFSR bits do not match bits expected from contenating with XOR gate outputs", $time);
        end

        // check that there are 2^{c_LFSR_BITS} - 1 unique, non-zero states
        // reset to start counting from seed
        tb_reset <= 1'b0;
        @(posedge tb_clock);
        tb_reset <= 1'b1;
        @(posedge tb_clock);

        // state should now be the seed value
        begin
            automatic bit seen_states [logic [c_LFSR_BITS-1:0]]; // store true\false values per LFSR state, accessed via LFSR state
            for (int i = 1; i < c_LFSR_PERIOD; i++) begin
                a_nonzero_state: assert (UUT.lfsr_bits != '0) else $error("%0t: LFSR in illegal all-zero state", $time);
                a_state_not_seen_before: assert (!seen_states.exists(UUT.lfsr_bits)) 
                else $error("%0t: LFSR state already seen before LFSR period exceeded: %b (iteration %d)", $time, UUT.lfsr_bits, i);
                seen_states[UUT.lfsr_bits] = 1'b1;
                @(posedge tb_clock);
                #c_WAIT_FOR_SIGNALS_TO_SETTLE;
            end
            a_return_to_seed: assert (UUT.lfsr_bits == UUT.c_LFSR_SEED) 
            else $error("%0t: LFSR bits did not cycle back to seed value after LFSR period (final state is %b)", $time, UUT.lfsr_bits);
        end

        $display("%0t: SUCCESS: all checks passed!", $time);
        $finish;
    end

    // In case the UUT hangs and never reaches $finish
    initial begin
        #10000;
        $error("ERROR: testbench timeout");
        $finish;
    end
endmodule
