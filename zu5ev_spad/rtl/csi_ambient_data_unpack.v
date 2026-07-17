
`timescale 1 ns / 1 ps

module csi_ambient_data_unpack
#(
  parameter PIXEL_PER_CLOCK = 4
)
(
  input wire axis_aclk,
  input wire axis_aresetn,

  input wire                          s_axis_tvalid,
  output wire                         s_axis_tready,
  input wire [12*PIXEL_PER_CLOCK-1:0] s_axis_tdata,
  input wire [9:0]                    s_axis_tdest,
  input wire                          s_axis_tlast,

  output wire                         m_axis_tvalid,
  input wire                          m_axis_tready,
  output wire [31:0]                  m_axis_tdata,
  output wire                         m_axis_tlast
);

  genvar jj;

  reg s_axis_tready_r, s_axis_tready_next;
  wire [7:0] s_axis_pixel [PIXEL_PER_CLOCK-1:0];
  assign s_axis_tready = s_axis_tready_r;

  reg m_axis_tvalid_r, m_axis_tvalid_next;
  reg [31:0] m_axis_tdata_r, m_axis_tdata_next;
  reg m_axis_tlast_r, m_axis_tlast_next;
  assign m_axis_tvalid = m_axis_tvalid_r;
  // do pixel reordering here
  wire [31:0] pixel_reorder = {10'h0, m_axis_tdata_r[15:10], m_axis_tdata_r[3:0], m_axis_tdata_r[23:16], m_axis_tdata_r[7:4]};
  assign m_axis_tdata = pixel_reorder;
  assign m_axis_tlast = m_axis_tlast_r;

  reg [12*PIXEL_PER_CLOCK-1:0] work_buffer_r, work_buffer_next;
  wire [7:0] buffer_pixel [PIXEL_PER_CLOCK-1:0];
  reg work_buffer_tlast_r, work_buffer_tlast_next;

generate
  for (jj = 0; jj < PIXEL_PER_CLOCK; jj = jj + 1) begin
    assign s_axis_pixel[jj] = s_axis_tdata[12*(jj+1)-1 -: 8];
    assign buffer_pixel[jj] = work_buffer_r[12*(jj+1)-1 -: 8];
  end
endgenerate

  localparam [2:0]
    STATE_IDLE = 0,
    STATE_PIXEL_1 = 1,
    STATE_PIXEL_2 = 2,
    STATE_PIXEL_3 = 3;

  reg [2:0] state_r, state_next;

  always @* begin
    state_next = STATE_IDLE;

    s_axis_tready_next = s_axis_tready & ~s_axis_tvalid;

    m_axis_tvalid_next = m_axis_tvalid & ~m_axis_tready;
    m_axis_tdata_next = m_axis_tdata_r;
    m_axis_tlast_next = m_axis_tlast_r;
    work_buffer_next = work_buffer_r;
    work_buffer_tlast_next = work_buffer_tlast_r;

    case (state_r)
      STATE_IDLE: begin
        state_next = STATE_IDLE;

        s_axis_tready_next = ~(m_axis_tvalid & ~m_axis_tready);

        if (s_axis_tvalid & s_axis_tready) begin
          // PIXEL 0
          m_axis_tdata_next = {8'h0, s_axis_pixel[2], s_axis_pixel[1], s_axis_pixel[0]};
          m_axis_tvalid_next = 1;
          m_axis_tlast_next = s_axis_tlast;
          work_buffer_next = s_axis_tdata;
          work_buffer_tlast_next = s_axis_tlast;

          s_axis_tready_next = 0;

          if (s_axis_tlast) begin
            state_next = STATE_IDLE;
          end
          else begin
            state_next = STATE_PIXEL_1;
          end
        end
      end

      STATE_PIXEL_1: begin
        state_next = STATE_PIXEL_1;

        s_axis_tready_next = ~(m_axis_tvalid & ~m_axis_tready);
        
        if (s_axis_tvalid & s_axis_tready) begin
          m_axis_tdata_next = {8'h0, s_axis_pixel[1], s_axis_pixel[0], buffer_pixel[3]};
          m_axis_tvalid_next = 1;
          m_axis_tlast_next = s_axis_tlast;
          work_buffer_next = s_axis_tdata;
          work_buffer_tlast_next = s_axis_tlast;

          s_axis_tready_next = 0;

          if (s_axis_tlast) begin
            state_next = STATE_IDLE;
          end
          else begin
            state_next = STATE_PIXEL_2;
          end
        end
      end

      STATE_PIXEL_2: begin
        state_next = STATE_PIXEL_2;

        s_axis_tready_next = ~(m_axis_tvalid & ~m_axis_tready);
        
        if (s_axis_tvalid & s_axis_tready) begin
          m_axis_tdata_next = {8'h0, s_axis_pixel[0], buffer_pixel[3], buffer_pixel[2]};
          m_axis_tvalid_next = 1;
          m_axis_tlast_next = 0;
          work_buffer_next = s_axis_tdata;
          work_buffer_tlast_next = s_axis_tlast;

          s_axis_tready_next = 0;

          state_next = STATE_PIXEL_3;
        end
      end

      STATE_PIXEL_3: begin
        state_next = STATE_PIXEL_3;

        s_axis_tready_next = 0;

        if (m_axis_tvalid & m_axis_tready) begin
          // PIXEL 3
          m_axis_tdata_next = {8'h0, buffer_pixel[3], buffer_pixel[2], buffer_pixel[1]};
          m_axis_tvalid_next = 1;
          m_axis_tlast_next = work_buffer_tlast_r;

          state_next = STATE_IDLE;
        end
      end

      default: ;
    endcase
  end

  always @(posedge axis_aclk) begin
    if (!axis_aresetn) begin
      state_r <= STATE_IDLE;
      s_axis_tready_r <= 0;
      m_axis_tvalid_r <= 0;
      m_axis_tdata_r <= 0;
      m_axis_tlast_r <= 0;
      work_buffer_r <= 0;
      work_buffer_tlast_r <= 0;
    end
    else begin
      state_r <= state_next;
      s_axis_tready_r <= s_axis_tready_next;
      m_axis_tvalid_r <= m_axis_tvalid_next;
      m_axis_tdata_r <= m_axis_tdata_next;
      m_axis_tlast_r <= m_axis_tlast_next;
      work_buffer_r <= work_buffer_next;
      work_buffer_tlast_r <= work_buffer_tlast_next;
    end
  end
  
endmodule
