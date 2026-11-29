
module arbiter #(
    parameter int WIDTH_REQUEST = 8,
                  POINTER_BITS = (WIDTH_REQUEST > 1) ? $clog2(WIDTH_REQUEST) : 1
)(
    input logic clk,
    input logic rst_n,
    input logic [WIDTH_REQUEST-1:0] req,
    input logic next,
    output logic valid,
    output logic [POINTER_BITS-1:0] grant
);

timeunit 1ns; 
timeprecision 1ns; 

logic [POINTER_BITS-1:0] ptr, ptr_comb;
logic [POINTER_BITS-1:0] grant_r;
logic valid_r;

logic [POINTER_BITS:0] cycle_pointer;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ptr     <= '0;
        grant_r <= '0;
        valid_r <= 1'b0;
    end else begin
        if (next) begin
            ptr     <= ptr_comb;
            grant_r <= grant;
            valid_r <= valid;
        end
    end
end

always_comb begin
    ptr_comb = ptr;
    grant = grant_r;
    valid = valid_r;
    cycle_pointer = 0;

    if (next) begin
        grant = '0;
        valid = 1'b0;

        for (int i = WIDTH_REQUEST-1; i >= 0; i--) begin
            cycle_pointer = (POINTER_BITS+1)'(ptr + i);

            if (cycle_pointer >= WIDTH_REQUEST)
                cycle_pointer = (POINTER_BITS+1)'(cycle_pointer - WIDTH_REQUEST);

            if (req[cycle_pointer]) begin
                valid = 1'b1;
                grant = (POINTER_BITS)'(cycle_pointer);

                if (cycle_pointer == WIDTH_REQUEST-1)
                    ptr_comb = '0;
                else
                    ptr_comb = POINTER_BITS'(cycle_pointer + 1'b1);
            end
        end
    end
end

endmodule
