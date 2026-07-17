module axis_mux
#(
    parameter DT0 = 6'h2C,
    parameter DT1 = 6'h30,
    parameter DT2 = 6'h31
)
((* X_INTERFACE_PARAMETER =
      "ASSOCIATED_BUSIF m_axis_dt0:m_axis_dt1:m_axis_dt2:s_axis" *)
    input wire axis_aclk,
    input wire axis_aresetn,

    input wire [9:0]   s_axis_tdest,
    output reg        s_axis_tready,
    input wire         s_axis_tvalid,
    input wire [47:0]  s_axis_tdata,
    input wire         s_axis_tlast,
    input wire         s_axis_tuser,

    output wire        m_axis_dt0_tvalid,
    input wire         m_axis_dt0_tready,
    output wire [47:0] m_axis_dt0_tdata,
    output wire        m_axis_dt0_tlast,
    output wire        m_axis_dt0_tuser,

    output wire        m_axis_dt1_tvalid,
    input wire         m_axis_dt1_tready,
    output wire [47:0] m_axis_dt1_tdata,
    output wire        m_axis_dt1_tlast,
    output wire        m_axis_dt1_tuser,

    output wire        m_axis_dt2_tvalid,
    input wire         m_axis_dt2_tready,
    output wire [47:0] m_axis_dt2_tdata,
    output wire        m_axis_dt2_tlast,
    output wire        m_axis_dt2_tuser
);

    wire [5:0] data_type = s_axis_tdest[9:4];

    assign m_axis_dt0_tdata = s_axis_tdata;
    assign m_axis_dt0_tlast = s_axis_tlast;
    assign m_axis_dt0_tuser = s_axis_tuser;

    assign m_axis_dt1_tdata = s_axis_tdata;
    assign m_axis_dt1_tlast = s_axis_tlast;
    assign m_axis_dt1_tuser = s_axis_tuser;

    assign m_axis_dt2_tdata = s_axis_tdata;
    assign m_axis_dt2_tlast = s_axis_tlast;
    assign m_axis_dt2_tuser = s_axis_tuser;

    assign m_axis_dt0_tvalid = (data_type == DT0) & s_axis_tvalid;
    assign m_axis_dt1_tvalid = (data_type == DT1) & s_axis_tvalid;
    assign m_axis_dt2_tvalid = (data_type == DT2) & s_axis_tvalid;

    always @* begin
        case(data_type)
            DT0: s_axis_tready = m_axis_dt0_tready;
            DT1: s_axis_tready = m_axis_dt1_tready;
            DT2: s_axis_tready = m_axis_dt2_tready;
            default: s_axis_tready = 1'b1;
        endcase
    end

endmodule
