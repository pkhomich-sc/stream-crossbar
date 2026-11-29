
module stream_xbar #(
    parameter T_DATA_WIDTH = 8,
              S_DATA_COUNT = 2,
              M_DATA_COUNT = 3,
              T_ID___WIDTH = $clog2(S_DATA_COUNT),
              T_DEST_WIDTH = $clog2(M_DATA_COUNT)
)(
    input logic clk,
    input logic rst_n,

    // multiple input streams
    input logic [T_DATA_WIDTH-1:0] s_data_i [S_DATA_COUNT-1:0],
    input logic [T_DEST_WIDTH-1:0] s_dest_i [S_DATA_COUNT-1:0],
    input logic [S_DATA_COUNT-1:0] s_last_i,
    input logic [S_DATA_COUNT-1:0] s_valid_i,
    output logic [S_DATA_COUNT-1:0] s_ready_o,

    // multiple output streams
    output logic [T_DATA_WIDTH-1:0] m_data_o [M_DATA_COUNT-1:0],
    output logic [T_ID___WIDTH-1:0] m_id_o [M_DATA_COUNT-1:0],
    output logic [M_DATA_COUNT-1:0] m_last_o,
    output logic [M_DATA_COUNT-1:0] m_valid_o,
    input logic [M_DATA_COUNT-1:0] m_ready_i
);

timeunit 1ns;
timeprecision 1ns;

// signals

typedef logic [S_DATA_COUNT-1:0] request_t [M_DATA_COUNT-1:0];
typedef enum logic { IDLE, TRANSFER } state_t;

request_t request;

logic [M_DATA_COUNT-1:0] next;
logic [M_DATA_COUNT-1:0] tran_done;
logic [M_DATA_COUNT-1:0] valid;
logic [T_ID___WIDTH-1:0] grant [M_DATA_COUNT-1:0];

state_t state   [M_DATA_COUNT-1:0];
state_t state_r [M_DATA_COUNT-1:0];

// REQUEST MASKING

always_ff @(posedge clk) begin
    if (!rst_n) begin

        for (int i = 0; i < M_DATA_COUNT; i++) begin
            state_r[i] <= IDLE;
        end
    end else begin
        for (int j = 0; j < M_DATA_COUNT; j++) begin
            state_r[j] <= state[j];
        end
    end
end


always_comb begin
    for (int i = 0; i < M_DATA_COUNT; i++) begin
        for (int j = 0; j < S_DATA_COUNT; j++) begin
          request[i][j] = s_valid_i[j] && (s_dest_i[j] == i);
        end
        tran_done[i] = m_valid_o[i] && m_ready_i[i] && m_last_o[i];
        next[i] = ( state_r[i] == IDLE );


        case (state_r[i])
        IDLE: begin
            state[i] = IDLE;
            if (valid[i] && !tran_done[i]) state[i] = TRANSFER;
        end

        TRANSFER: begin
            state[i] = TRANSFER;
            if (tran_done[i]) state[i] = IDLE;
        end

        default: state[i] = IDLE;
        endcase
    end
end


// REQUEST ARBITRATION
genvar j;
generate
    for ( j = 0; j < M_DATA_COUNT; j = j + 1) begin : gen_arbiter

        arbiter #(
            .WIDTH_REQUEST ( S_DATA_COUNT )
        ) u_rr_arbiter (
            .clk   ( clk        ),
            .rst_n ( rst_n      ),
            .req   ( request[j] ),
            .next  ( next[j]    ),
            .grant ( grant[j]   ),
            .valid ( valid[j]   )
        );

    end
endgenerate


// MASTER OUTPUTS ESTABLISHMENT

always_comb begin
    s_ready_o = '0;

    for (int i = 0; i < M_DATA_COUNT; i++) begin
        m_data_o[i]  = '0;
        m_id_o[i]    = '0;
        m_valid_o[i] = '0;
        m_last_o[i]  = '0;

        if (valid[i]) begin
            m_data_o[i]         = s_data_i[grant[i]];
            m_id_o[i]           = grant[i];
            m_valid_o[i]        = s_valid_i[grant[i]];
            m_last_o[i]         = s_last_i[grant[i]];
            s_ready_o[grant[i]] = m_ready_i[i];
        end
    end
end

endmodule
