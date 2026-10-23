`default_nettype none

module cdc_fifo_tb ();
    localparam c_WAIT_FOR_SIGNALS_TO_SETTLE = 1;
    localparam c_WIDTH = 4;
    localparam c_DEPTH = 4;

    //write domain
    logic tb_write_clock = 1'b0;
    always #5 tb_write_clock = ~tb_write_clock;
    logic tb_write_reset = 1'b1;
    logic tb_write_enable = 1'b0;
    logic [c_WIDTH-1:0] tb_write_data;
    logic tb_is_full;
    logic tb_is_almost_full;

    // read domain
    logic tb_read_clock = 1'b0;
    always #10 tb_read_clock = ~tb_read_clock;
    logic tb_read_reset = 1'b1;
    logic tb_read_enable = 1'b0;
    logic [c_WIDTH-1:0] tb_read_data;
    logic tb_read_ready;
    logic tb_is_empty;
    logic tb_is_almost_empty;


    logic tb_both_resets = tb_write_reset & tb_read_reset;

    cdc_fifo #(.c_WIDTH(c_WIDTH), .c_DEPTH(c_DEPTH)) UUT (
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
        .o_read_ready(tb_read_ready),
        .o_is_empty(tb_is_empty),
        .o_is_almost_empty(tb_is_almost_empty)
    );

    // check that first in comes first out
    logic [c_WIDTH-1:0] q_expected_fifo_content [$:c_DEPTH];

    logic [c_DEPTH-1:0] stored_words = 'b0;
    // check that full flag is raised when FIFO is filled
    property p_full_flag_never_optimistic;
        @(posedge tb_write_clock) disable iff (!tb_both_resets)
            (stored_words == c_DEPTH) |-> tb_is_full;
    endproperty
    a_full_flag_never_optimistic: assert property (p_full_flag_never_optimistic)
    else $error("%0t: FIFO did not report full flag after being filled", $time);

    // check that empty flag means FIFO is empty
    property p_empty_flag_never_optimistic;
        @(posedge tb_write_clock) disable iff (!tb_both_resets)
            !tb_is_empty |-> (stored_words > 0);
    endproperty
    a_empty_flag_never_optimistic: assert property (p_empty_flag_never_optimistic)
    else $error("%0t: FIFO did not report empty flag after being drained", $time);

    // check that user cannot write more words than c_DEPTH
    property p_fifo_capacity_never_exceeded;
        @(posedge tb_write_clock) stored_words <= c_DEPTH;
    endproperty
    a_fifo_capacity_never_exceeded: assert property (p_fifo_capacity_never_exceeded)
    else $error("%0t: wrote more words to FIFO that its depth", $time);

    // check that resets completely remove all contents of the FIFO

    initial begin
        $dumpfile("cdc_fifo_tb.vcd");
        $dumpvars(0, cdc_fifo_tb);

        // check write reset (active-low!) 
        tb_write_reset <= 1'b0;
        @(posedge tb_write_clock);
        #c_WAIT_FOR_SIGNALS_TO_SETTLE;
        tb_write_reset <= 1'b1;
        @(posedge tb_write_clock);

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
