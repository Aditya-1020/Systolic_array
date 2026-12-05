`default_nettype none
module arith_equiv
    import array_pkg::*;
(
    input  logic signed [p_DW-1:0]         a,
    input  logic signed [p_DW-1:0]         w,
    input  logic        [p_ACC_W-1:0]      psum,
    input  logic signed [p_ACC_W-1:0]      acc,
    input  logic        [p_rq_mult_w-1:0]  mult,
    input  logic        [p_rq_shift_w-1:0] shift,
    input  logic signed [p_DW-1:0]         zp,
    output logic                           ok_mac,
    output logic                           ok_rq
);
assign ok_mac = mac(a, w, psum) == p_ACC_W'(psum + p_ACC_W'(a * w));

function automatic logic signed [p_DW-1:0] requant_ref(input longint acc_v, mult_v, input int shift_v, input longint zp_v);
    longint x;
    x = acc_v * mult_v;
    if (shift_v != 0) x += longint'(1) << (shift_v - 1);
    x = (x >>> shift_v) + zp_v;
    return (x > 127) ? 8'sd127 : (x < -128) ? -8'sd128 : x[p_DW-1:0];
endfunction

rq_t rq;
assign rq    = '{mult: mult, shift: shift, zp: zp};
assign ok_rq = requant(acc, rq) == requant_ref(longint'(acc), longint'(mult), int'(shift), longint'(zp));
endmodule
`default_nettype wire
