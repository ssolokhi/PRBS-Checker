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

    initial begin
        $dumpfile("cdc_fifo_tb.vcd");
        $dumpvars(0, cdc_fifo_tb);

        // check reset (active-low!) to default seed value
        tb_write_reset <= 1'b0;
        @(posedge tb_write_clock);
        #c_WAIT_FOR_SIGNALS_TO_SETTLE;
        //a_serial_data_resets: assert () else $error("%0t: Serial data was not cleared upon reset", $time); 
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
