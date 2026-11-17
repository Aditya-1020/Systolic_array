`default_nettype none
module pe #(
    parameter int DW = 8,
    parameter int ACC_W = 19
) (
    input  logic i_clk_w,
    input  logic i_clk_adv,

    input  logic signed [DW-1:0] i_w,
    input  logic signed [DW-1:0] i_a,
    input  logic signed [ACC_W-1:0] i_psum,

    output logic signed [DW-1:0] o_w,
    output logic signed [DW-1:0] o_a,
    output logic signed [ACC_W-1:0] o_psum
);

localparam int NPP = (DW + 1) / 2;

// s1 capture
logic signed [DW-1:0] a_q;
logic signed [DW-1:0] w_q;
logic signed [ACC_W-1:0] psum_q;

always_ff @(posedge i_clk_w) begin
    o_w <= i_w;
end

always_ff @(posedge i_clk_adv) begin
    a_q<= i_a;
    w_q <= o_w;
    psum_q <= i_psum;
end

// s2; raid 4 booth partial prod
logic [2*NPP:0] booth_bits;

logic signed [DW+1:0] pp_raw [0:NPP-1];
logic signed [ACC_W-1:0] pp_ext [0:NPP-1];
logic signed [ACC_W-1:0] pp_shifted [0:NPP-1];

function automatic logic signed [DW+1:0] booth_pp(
    input logic [2:0] code,
    input logic signed [DW-1:0] m
);
    logic signed [DW+1:0] m_ext;
    begin
        m_ext = {{2{m[DW-1]}}, m};

        case (code)
            3'b001, 3'b010: booth_pp = m_ext;
            3'b011: booth_pp = m_ext <<< 1;
            3'b100: booth_pp = -(m_ext <<< 1);
            3'b101, 3'b110: booth_pp = -m_ext;
            default: booth_pp = '0;
        endcase
    end
endfunction

assign booth_bits = {{(2*NPP-DW){w_q[DW-1]}}, w_q, 1'b0};

always_comb begin
    for (int k = 0; k < NPP; k++) begin
        pp_raw[k] = booth_pp(booth_bits[2*k +: 3], a_q);
        pp_ext[k] = {{(ACC_W-(DW+2)){pp_raw[k][DW+1]}}, pp_raw[k]};
        pp_shifted[k] = pp_ext[k] <<< (2*k);
    end
end

// s2: pprod
logic [ACC_W-1:0] pp0_q, pp1_q;
logic [ACC_W-1:0] pp2_q, pp3_q;
logic signed [ACC_W-1:0] psum_s2_q;
always_ff @(posedge i_clk_adv) begin
    pp0_q <= pp_shifted[0];
    pp1_q <= pp_shifted[1];
    pp2_q <= pp_shifted[2];
    pp3_q <= pp_shifted[3];
    psum_s2_q <= psum_q;
end

function automatic logic [ACC_W-1:0] csa_sum(input logic [ACC_W-1:0] x, y, z);
    csa_sum = x ^ y ^ z;
endfunction

function automatic logic [ACC_W-1:0] csa_carry(input logic [ACC_W-1:0] x, y, z);
    logic [ACC_W-1:0] majority;
    begin
        majority = (x & y) | (x & z) | (y & z);
        csa_carry = {majority[ACC_W-2:0], 1'b0};
    end
endfunction

// csa: 4 partial prods -> 3 operands
logic [ACC_W-1:0] s1_q, c1_q;
logic [ACC_W-1:0] pp3_s3_q;
logic signed [ACC_W-1:0] psum_s3_q;
always_ff @(posedge i_clk_adv) begin
    s1_q <= csa_sum(pp0_q, pp1_q, pp2_q);
    c1_q <= csa_carry(pp0_q, pp1_q, pp2_q);
    pp3_s3_q <= pp3_q;
    psum_s3_q <= psum_s2_q;
end

// s4: csa 3 operand -> 2 operand
logic [ACC_W-1:0] s2_q, c2_q;
logic signed [ACC_W-1:0] psum_s4_q;
always_ff @(posedge i_clk_adv) begin
    s2_q <= csa_sum(s1_q, c1_q, pp3_s3_q);
    c2_q <= csa_carry(s1_q, c1_q, pp3_s3_q);
    psum_s4_q <= psum_s3_q;
end

// s5: psum csa
logic [ACC_W-1:0] s3_q, c3_q;
always_ff @(posedge i_clk_adv) begin
    s3_q <= csa_sum(s2_q, c2_q, psum_s4_q);
    c3_q <= csa_carry(s2_q, c2_q, psum_s4_q);
end

// s6: carry propagation 
always_ff @(posedge i_clk_adv) begin
    o_psum <= $signed(s3_q) + $signed(c3_q);
end

// activation alignment
logic signed [DW-1:0] a_pipe [1:4];
always_ff @(posedge i_clk_adv) begin
    a_pipe[1] <= a_q;
    a_pipe[2] <= a_pipe[1];
    a_pipe[3] <= a_pipe[2];
    a_pipe[4] <= a_pipe[3];
    o_a <= a_pipe[4];
end

endmodule
`default_nettype wire
