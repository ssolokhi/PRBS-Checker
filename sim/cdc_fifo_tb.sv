`default_nettype none

module cdc_fifo_tb ();
    localparam c_WIDTH = 4;
    localparam c_DEPTH = 8;
    localparam c_ALMOST_FULL_LEVEL = 2;
    localparam c_ALMOST_EMPTY_LEVEL = 2;

    localparam c_WAIT_FOR_SIGNALS_TO_SETTLE = 1;
    //write domain
    parameter int c_WRITE_CLOCK_PERIOD = 10;
    logic tb_write_clock = 1'b0;
    always #(c_WRITE_CLOCK_PERIOD / 2) tb_write_clock = ~tb_write_clock;
    logic tb_write_reset = 1'b1;
    logic tb_write_enable = 1'b0;
    logic [c_WIDTH-1:0] tb_write_data;
    logic tb_is_full;
    logic tb_is_almost_full;

    // read domain
    parameter int c_READ_CLOCK_PERIOD = 10;
    parameter int c_RELATIVE_PHASE = 0;
    logic tb_read_clock = 1'b0;
    initial begin // initial block neeed to introduce a phase
        #(c_RELATIVE_PHASE);
        forever #(c_READ_CLOCK_PERIOD / 2) tb_read_clock = ~tb_read_clock;
    end
    logic tb_read_reset = 1'b1;
    logic tb_read_enable = 1'b0;
    logic [c_WIDTH-1:0] tb_read_data;
    logic tb_is_empty;
    logic tb_is_almost_empty;


    logic tb_both_resets_deasserted;
    assign tb_both_resets_deasserted = tb_write_reset & tb_read_reset;

    cdc_fifo #(.c_WIDTH(c_WIDTH), 
        .c_DEPTH(c_DEPTH),
        .c_ALMOST_FULL_LEVEL(c_ALMOST_FULL_LEVEL),
        .c_ALMOST_EMPTY_LEVEL(c_ALMOST_EMPTY_LEVEL)
    ) UUT (
        .i_write_clock(tb_write_clock),
        .i_write_reset(tb_write_reset),
        .i_write_enable(tb_write_enable),
        .i_write_data(tb_write_data),
        .o_is_full(tb_is_full),
        .o_is_almost_full(tb_is_almost_full),
        .i_read_clock(tb_read_clock),
        .i_read_reset(tb_read_reset),
        .i_read_enable(tb_read_enable),
        .o_read_data(tb_read_data),
        .o_is_empty(tb_is_empty),
        .o_is_almost_empty(tb_is_almost_empty)
    );

    task automatic t_reset_both_clock_domains();
        tb_write_reset <= 1'b0;
        tb_read_reset <= 1'b0;
        if (c_WRITE_CLOCK_PERIOD >= c_READ_CLOCK_PERIOD) repeat(2) @(posedge tb_write_clock);
        else repeat(2) @(posedge tb_read_clock);
        tb_write_reset <= 1'b1;
        tb_read_reset <= 1'b1;
    endtask

    // check that first in comes first out
    logic [c_WIDTH-1:0] q_expected_fifo_content [$]; // unbounded to allow overflow checks
    int unsigned stored_words = 0;

    task automatic t_write_word(input logic [c_WIDTH-1:0] i_data);
        tb_write_data <= i_data;
        tb_write_enable <= 1'b1;
        @(posedge tb_write_clock); // must see at least 1 posedge to enable writing
        while (tb_is_full) @(posedge tb_write_clock); // wait for space in FIFO
        #c_WAIT_FOR_SIGNALS_TO_SETTLE;
        tb_write_data <= 'b0;
        tb_write_enable <= 1'b0;
        #c_WAIT_FOR_SIGNALS_TO_SETTLE; 
        stored_words++;
        q_expected_fifo_content.push_back(i_data);
    endtask

    task automatic t_read_word();
        logic [c_WIDTH-1:0] observed_data, expected_data;
        while (tb_is_empty) begin 
            @(posedge tb_read_clock); // wait for data in FIFO
            #c_WAIT_FOR_SIGNALS_TO_SETTLE;
        end
        observed_data = tb_read_data;
        tb_read_enable <= 1'b1;
        @(posedge tb_read_clock); // must see at least 1 posedge to enable reading
        tb_read_enable <= 1'b0;
        #c_WAIT_FOR_SIGNALS_TO_SETTLE;
        stored_words--;
        a_queue_not_empty: assert (q_expected_fifo_content.size() > 0)
        else $error("%0t: DUT allowed reading, but model is empty", $time);
        expected_data = q_expected_fifo_content.pop_front();
        a_data_order_respected: assert (observed_data == expected_data)
        else $error("%0t: expected to read %h, got %h instead", $time, expected_data, observed_data);
    endtask

    localparam c_N_TEST_WORDS = 100;
    localparam c_MAX_WRITE_CYCLES_TO_WAIT = 10;
    localparam c_MAX_READ_CYCLES_TO_WAIT = 10;

    task automatic t_parallel_write_and_read();
        fork // ensures execution of read and write in parallel threads
            repeat (c_N_TEST_WORDS) begin
                repeat ($urandom_range(c_MAX_WRITE_CYCLES_TO_WAIT)) @(posedge tb_write_clock);
                #c_WAIT_FOR_SIGNALS_TO_SETTLE;
                t_write_word(c_WIDTH'($urandom));
            end
            repeat (c_N_TEST_WORDS) begin
                repeat ($urandom_range(c_MAX_READ_CYCLES_TO_WAIT)) @(posedge tb_read_clock);
                #c_WAIT_FOR_SIGNALS_TO_SETTLE;
                t_read_word();
            end
        join
    endtask

    // check that (almost) full flag is raised when FIFO is (almost) filled
    property p_full_flag_raised_correctly;
        @(posedge tb_write_clock) disable iff (!tb_both_resets_deasserted)
            (stored_words == c_DEPTH) |-> tb_is_full;
    endproperty
    a_full_flag_raised_correctly: assert property (p_full_flag_raised_correctly)
    else $error("%0t: FIFO did not report full flag after being filled", $time);

    property p_almost_full_flag_raised_correctly;
        @(posedge tb_write_clock) disable iff (!tb_both_resets_deasserted)
            (stored_words >= c_DEPTH - c_ALMOST_FULL_LEVEL) |-> tb_is_almost_full;
    endproperty
    a_almost_full_flag_raised_correctly: assert property (p_almost_full_flag_raised_correctly)
    else $error("%0t: FIFO did not report almost full flag after being almost filled", $time);

    int unsigned n_full_flag_seen = 0;
    c_full_flag_seen: cover property (
        @(posedge tb_write_clock) disable iff (!tb_both_resets_deasserted)
        $rose((stored_words == c_DEPTH) && tb_is_full)) n_full_flag_seen++;

    int unsigned n_empty_flag_seen = 0;
    c_empty_flag_seen: cover property (
        @(posedge tb_read_clock) disable iff (!tb_both_resets_deasserted)
        $rose((stored_words == 0) && tb_is_empty)) n_empty_flag_seen++;

    // check that (almost) empty flag is raised when FIFO is (almost) drained
    property p_empty_flag_raised_correctly;
        @(posedge tb_read_clock) disable iff (!tb_both_resets_deasserted)
            (stored_words == 0) |-> tb_is_empty;
    endproperty
    a_empty_flag_raised_correctly: assert property (p_empty_flag_raised_correctly)
    else $error("%0t: FIFO did not report empty flag after being drained", $time);

    property p_almost_empty_raised_correctly;
        @(posedge tb_read_clock) disable iff (!tb_both_resets_deasserted)
            (stored_words <= c_ALMOST_EMPTY_LEVEL) |-> tb_is_almost_empty;
    endproperty
    a_almost_empty_raised_correctly: assert property (p_almost_empty_raised_correctly)
    else $error("%0t: FIFO did not report almost empty flag after being almost drained", $time);

    // check that user cannot write more words than c_DEPTH
    property p_fifo_capacity_never_exceeded;
        @(posedge tb_write_clock) disable iff (!tb_both_resets_deasserted)
        stored_words <= c_DEPTH;
    endproperty
    a_fifo_capacity_never_exceeded: assert property (p_fifo_capacity_never_exceeded)
    else $error("%0t: wrote more words to FIFO that its depth", $time);

    // check that deasserting both resets clears the FIFO
    property p_deasserting_both_resets_clears_fifo;
        // since pointers hold an extra bit to distinguish empty\full case, 
        // both tb_is empty = 1'b1 and tb_is_full = 1'b0 have hold
        // ##[1:3] allow 2-cycle pointers to settle for sure
        @(posedge tb_write_clock) 
        (!tb_both_resets_deasserted) |-> ##[1:3] (tb_is_empty && !tb_is_full);
    endproperty
    a_deasserting_both_resets_clears_fifo: assert property (p_deasserting_both_resets_clears_fifo)
    else $error("%0t: Deasserting both resets did not clear FIFO", $time);


    int unsigned seed;
    initial begin
        // supply seed to executable: ./VSimCdcFifo +verilator+seed+<SEED>
        $display("Testbench seed is %d", $get_initial_random_seed());
        $dumpfile("cdc_fifo_tb.vcd");
        $dumpvars(0, cdc_fifo_tb);

        // check that reset clears FIFO
        t_reset_both_clock_domains();

        // check that filling FIFO, then draining FIFO works
        repeat (c_DEPTH) t_write_word(c_WIDTH'($urandom));
        repeat (c_DEPTH) t_read_word();

        // check that FIFO ordering is obeyed when write and read 
        // happen in parallel
        t_parallel_write_and_read();
        #c_WAIT_FOR_SIGNALS_TO_SETTLE;
        a_no_words_left: assert (stored_words == 0 && q_expected_fifo_content.size() == 0)
        else $error("%0t: Queue was not drained, %0d words stored, %0d words left in queue",
            $time, stored_words, q_expected_fifo_content.size());

        a_full_flag_seen: assert (n_full_flag_seen > 0)
        else $error("%0t: full flag did not rise once", $time);
        a_empty_flag_seen: assert (n_empty_flag_seen > 0)
        else $error("%0t: empty flag did not rise once", $time);

        $display("%0t: SUCCESS: all checks passed!", $time);
        $finish;
    end

    // In case the UUT hangs and never reaches $finish

    int longer_period = (c_WRITE_CLOCK_PERIOD >= c_READ_CLOCK_PERIOD) ? c_WRITE_CLOCK_PERIOD : c_READ_CLOCK_PERIOD;
    initial begin
        #(c_N_TEST_WORDS * 100 * longer_period);
        $error("ERROR: testbench timeout");
        $finish;
    end
endmodule
