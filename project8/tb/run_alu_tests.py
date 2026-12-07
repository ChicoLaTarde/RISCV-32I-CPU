"""Independent arithmetic/shift/compare vectors for the shared ALU datapath."""
from pathlib import Path
import itertools
import random
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
MASK=(1<<32)-1


def signed(x): return x if x<1<<31 else x-(1<<32)


def main():
    rng=random.Random(0xA4EA)
    edge=[0,1,2,31,32,0x7fffffff,0x80000000,0xfffffffe,0xffffffff]
    pairs=list(itertools.product(edge,repeat=2))+[(rng.getrandbits(32),rng.getrandbits(32)) for _ in range(512)]
    records=[]
    for a,b in pairs:
        for control in range(64):
            op=control&7;sub=(control>>3)&1;unsigned=(control>>4)&1;arith=(control>>5)&1
            lt=int(a<b) if unsigned else int(signed(a)<signed(b))
            value=[a-b if sub else a+b,a<<(b&31),lt,lt,a^b,
                   (signed(a) if arith else a)>>(b&31),a|b,a&b][op]&MASK
            records.append('%02x%08x%08x%08x%02x'%(control,a,b,value,int(a==b)|(lt<<1)))
    tb='''module alu_vectors;
reg [111:0] vectors[0:COUNT-1];
reg [31:0] a,b;reg [7:0] control;wire [31:0] value;wire eq,lt;
integer n;
alu dut(.i_opsel(control[2:0]),.i_sub(control[3]),.i_unsigned(control[4]),
 .i_arith(control[5]),.i_op1(a),.i_op2(b),.o_result(value),.o_eq(eq),.o_slt(lt));
initial begin
 $readmemh("vectors.mem",vectors);
 for(n=0;n<COUNT;n=n+1) begin
  control=vectors[n][111:104];a=vectors[n][103:72];b=vectors[n][71:40];#1;
  if(value!==vectors[n][39:8] || eq!==vectors[n][0] || lt!==vectors[n][1])
   $fatal(1,"ALU mismatch vector %0d control %h a %h b %h got %h",n,control,a,b,value);
 end
 $display("PASS: COUNT independent ALU vectors, all operations and mode controls");$finish;
end
endmodule'''.replace('COUNT',str(len(records)))
    with tempfile.TemporaryDirectory(prefix='p8-alu-') as tmp:
        directory=Path(tmp);(directory/'vectors.mem').write_text('\n'.join(records)+'\n')
        (directory/'tb.sv').write_text(tb)
        subprocess.run(['iverilog','-g2012','-s','alu_vectors','-o',directory/'sim',ROOT/'rtl/alu.v',directory/'tb.sv'],check=True)
        subprocess.run(['vvp',str(directory/'sim')],cwd=directory,check=True)


if __name__=='__main__': main()
