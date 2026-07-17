/*
* Date: 5/25/2021
* Author(s): igor.semenov@cepton.com
* Description: Controls ready and valid signals
* to allow processing each data item of the input stream in STATE_COUNT cycles.
* The data of the input stream is held for the first CC only.
* The output data must be written when state == STATE_COUNT - 1 (last state).
*/

module stream_sequencer (
    input logic reset,
    input logic clock,

    // Stream with input data
    Stream.slave in,

    // Stream with processed data
    Stream.master out,

    // Current state to decide which step of computation to perform
    Stream.master state
);

    always_comb begin
        // Do not stall by default
        state.valid = 1'b1;

        // Stall if there is no input data when it's needed (state 0)
        if (state.data == state.data.first()) begin
            state.valid = in.valid;
        end
    end

    always_ff @(posedge clock) begin
        if (reset) begin
            out.valid <= 1'b0;
            state.data <= state.data.first();
        end

        else begin
            out.valid <= 1'b0;

            if (state.valid) begin
                if (state.data == state.data.last()) begin
                    out.valid <= 1'b1;
                end

                state.data <= state.data.next();
            end
        end
    end

endmodule
