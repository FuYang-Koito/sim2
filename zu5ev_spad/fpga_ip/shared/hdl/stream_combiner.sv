/*
* Date: 5/25/2021
* Author(s): igor.semenov@cepton.com
* Description: Merges INPUT_COUNT streams into one, interleaving their data items.
* Currently the input stream with a lower index has higher priority.
* This may change in the future.
*/

module stream_combiner #(
    type Signal_t,
    int INPUT_COUNT // The number of input streams
)(
    input logic reset,
    input logic clock,

    // Input streams to be merged
    Stream.slave in[INPUT_COUNT],

    // The merged output stream
    Stream.master out
);

    logic in_valid[INPUT_COUNT];
    Signal_t in_data[INPUT_COUNT];
    logic cache_valid[INPUT_COUNT];
    Signal_t cache_data[INPUT_COUNT];

    // Need this mess because of interface array limitations
    generate
    genvar i;
    for (i = 0; i < INPUT_COUNT; i++) begin
        assign in_valid[i] = in[i].valid;
        assign in_data[i] = in[i].data;
    end
    endgenerate


    always_ff @(posedge clock) begin
        out.valid <= 1'b0;

        if (reset) begin
            cache_valid <= '{INPUT_COUNT{1'b0}};
        end

        else begin
            for(int i = 0; i < INPUT_COUNT; i++) begin
                if (cache_valid[i]) begin
                    out.valid <= 1'b1;
                    out.data <= cache_data[i];
                    cache_valid[i] <= 1'b0;
                    break;
                end
            end

            for(int i = 0; i < INPUT_COUNT; i++) begin
                if (in_valid[i]) begin
                    cache_valid[i] <= 1'b1;
                    cache_data[i] <= in_data[i];
                end
            end
        end
    end

endmodule
