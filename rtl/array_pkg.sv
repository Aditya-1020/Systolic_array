`default_nettype none

`ifndef ARRAY_TILE
`define ARRAY_TILE 4
`endif

package array_pkg;

localparam int p_N = 16;
localparam int p_DW = 8;
localparam int p_ACC_W = 2 * p_DW + $clog2(p_N);
localparam int p_tile = `ARRAY_TILE;
localparam int p_total_lat = 2 * p_N;   // skew, array, deskew, + 1 for the column adder
localparam int p_booth_pp = (p_DW + 1) / 2;

localparam int p_sram_w = 64;
localparam int p_sram_depth = 64;
localparam int p_row_w = p_N * p_DW;
localparam int p_row_bytes = p_row_w / 8;
localparam int p_buf_rows = p_sram_depth;
localparam int p_row_addr_w = $clog2(p_buf_rows);
localparam int p_nbufs = 8;
localparam int p_buf_w = $clog2(p_nbufs);
localparam int p_w_slots = p_buf_rows / p_N;
localparam int p_slot_w = $clog2(p_w_slots);
localparam int p_host_addr_w = $clog2(p_row_bytes) + p_row_addr_w + p_buf_w;

localparam int p_job_queue = 4;
localparam int p_q_count_w = $clog2(p_job_queue + 1);
localparam int p_rq_mult_w = 16;
localparam int p_rq_shift_w = 5;
localparam int p_rq_w = p_ACC_W + p_rq_mult_w + 2;
localparam int p_rq_lat = 5;
localparam int p_rq_half = p_rq_mult_w / 2;
localparam int p_rq_pw = p_ACC_W + p_rq_half + 1;

localparam int p_apb_addr_w = 32;
localparam int p_apb_data_w = 32;

typedef struct packed {
    logic [p_rq_mult_w-1:0] mult;
    logic [p_rq_shift_w-1:0] shift;
    logic signed [p_DW-1:0] zp;
} rq_t;

// a psum in carry-save form: its value is s + c (mod 2^p_ACC_W)
typedef struct packed {
    logic [p_ACC_W-1:0] c;
    logic [p_ACC_W-1:0] s;
} psum_t;

typedef struct packed {
    logic [p_ACC_W-1:2] c;
    logic [p_ACC_W-1:0] s;
} psum_link_t;

typedef struct packed {
    logic reuse_w;
    logic [p_slot_w-1:0] w_slot;
    logic [p_buf_w-1:0] w_buf;
    logic [p_buf_w-1:0] r_buf;
    logic [p_buf_w-1:0] a_buf;
    logic [p_row_addr_w-1:0] rows_m1;
    rq_t rq;
} job_t;

function automatic logic booth_neg(input logic [2:0] code);
    return code[2] & ~(code[1] & code[0]);
endfunction

function automatic logic [p_ACC_W-1:0] booth_row(input logic [2:0] code, input logic signed [p_DW-1:0] a);
    logic [p_ACC_W-1:0] m;
    case (code)
        3'b001, 3'b010, 3'b101, 3'b110: m = p_ACC_W'(a);
        3'b011, 3'b100: m = p_ACC_W'(a) << 1;
        default: m = '0;
    endcase
    return booth_neg(code) ? ~m : m;
endfunction

// 3:2 carry-save adder on whole words: x + y + z = s + c (mod 2^p_ACC_W)
function automatic psum_t csa(input logic [p_ACC_W-1:0] x, y, z);
    psum_t r;
    r.s = x ^ y ^ z;
    r.c = ((x & y) | (y & z) | (z & x)) << 1;
    return r;
endfunction


function automatic psum_t mac(input logic signed [p_DW-1:0] a, input logic signed [p_DW-1:0] w, input psum_t psum);
    logic [2*p_booth_pp:0] bits;
    logic [p_ACC_W-1:0] row [p_booth_pp];
    logic [p_booth_pp-1:0] neg;
    psum_t l1, l2a, l2b, l3, l4;
    bits = {{(2*p_booth_pp-p_DW){w[p_DW-1]}}, w, 1'b0};
    for (int k = 0; k < p_booth_pp; k++) begin
        neg[k] = booth_neg(bits[2*k +: 3]);
        row[k] = booth_row(bits[2*k +: 3], a) << (2*k);
    end
    for (int k = 1; k < p_booth_pp; k++) begin
        row[k][2*k-2] = neg[k-1];
    end
    l1 = csa(psum.s, psum.c, p_ACC_W'(neg[p_booth_pp-1]) << (2*p_booth_pp-2));
    l2a = csa(row[0], row[1], row[2]);
    l2b = csa(row[3], l1.s, l1.c);
    l3 = csa(l2a.s, l2a.c, l2b.s);
    l4 = csa(l3.s, l3.c, l2b.c);
    return l4;
endfunction

function automatic psum_link_t psum_link(input psum_t p);
    return '{c: p.c[p_ACC_W-1:2], s: p.s};
endfunction

function automatic psum_t psum_unlink(input psum_link_t p);
    return '{c: {p.c, 2'b00}, s: p.s};
endfunction

function automatic logic [p_DW-1:0] requant(input logic signed [p_ACC_W-1:0] acc, input rq_t rq);
    logic signed [p_rq_pw-1:0] lo, hi;
    logic signed [p_rq_w-1:0] x;
    lo = p_rq_pw'(acc) * $signed({1'b0, rq.mult[p_rq_half-1:0]});
    hi = p_rq_pw'(acc) * $signed({1'b0, rq.mult[2*p_rq_half-1:p_rq_half]});
    x = (p_rq_w'(hi) <<< p_rq_half) + p_rq_w'(lo);
    if (rq.shift != 0) begin
        x = x + (p_rq_w'(1) <<< (rq.shift - 1'b1));
    end
    x = (x >>> rq.shift) + p_rq_w'($signed(rq.zp));
    if (x > p_rq_w'(2**(p_DW-1) - 1)) begin
        return p_DW'(2**(p_DW-1) - 1);
    end
    if (x < -p_rq_w'(2**(p_DW-1))) begin
        return p_DW'(-(2**(p_DW-1)));
    end
    return x[p_DW-1:0];
endfunction

endpackage
`default_nettype wire
