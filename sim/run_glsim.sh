#!/bin/bash
# 门级仿真：RTL 与综合后网表逐拍比对 tx（SDF 反标，带延时）
exec > /root/gl_sim.log 2>&1
set -x

WORK=/root/glsim
rm -rf $WORK
mkdir -p $WORK
cd $WORK

NORDES=$(ls -d /root/work/designs/counter_uart/runs/RUN_* | tail -1)
echo "NORDES=$NORDES"

cp "/mnt/d/芯片EDA/setup/gl_sim/tb.v" .
cp "$NORDES/results/synthesis/counter_uart.v" netlist.v
cp "$NORDES/results/synthesis/counter_uart.sdf" design.sdf
cp "/root/work/designs/counter_uart/src/counter_uart.v" rtl.v
ls -la

echo "########## 1) RTL 仿真"
docker run --rm -v /root/glsim:/w -v /root/pdk:/pdk -w /w efabless/openlane:latest bash -lc '
iverilog -g2012 -o rtl.vvp -DOUT_FILE=\"rtl_tx.txt\" tb.v rtl.v && vvp rtl.vvp
'

echo "########## 2) 门级仿真（网表 + 单元模型 + SDF）"
docker run --rm -v /root/glsim:/w -v /root/pdk:/pdk -w /w efabless/openlane:latest bash -lc '
python3 - <<PY
import re
src = open("/pdk/sky130A/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v").read()
# 去掉 lpflow_* 特殊电源单元（其中 specify 引用了未声明的 VPWR，iverilog 无法 elaborate）
out=[]; i=0
while True:
    m = re.search(r"module\s+sky130_fd_sc_hd__lpflow_\w+", src[i:])
    if not m: out.append(src[i:]); break
    s = i + m.start()
    e = src.find("endmodule", s)
    out.append(src[i:s]); i = e + len("endmodule")
open("sky130_patched.v","w").write("".join(out))
print("patched library written")
PY
iverilog -g2012 -gspecify -o gl.vvp -DSDF -DSDF_FILE=\"design.sdf\" -DOUT_FILE=\"gl_tx.txt\" \
  tb.v netlist.v sky130_patched.v /pdk/sky130A/libs.ref/sky130_fd_sc_hd/verilog/primitives.v
vvp gl.vvp
'

echo "########## 3) 结果"
wc -l rtl_tx.txt gl_tx.txt 2>/dev/null
if diff -q rtl_tx.txt gl_tx.txt > /dev/null 2>&1; then
  echo "RESULT: RTL 与门级网表 tx 逐拍完全一致"
else
  echo "RESULT: 有差异（前 20 行 diff）："
  diff rtl_tx.txt gl_tx.txt | head -20
fi

python3 - <<'PY'
import os
def decode(path, cpb=868):
    b=[l.strip() for l in open(path) if l.strip()]
    n=len(b); out=[]; i=0
    while i < n-cpb*10:
        if b[i]=='1' and i+1<n and b[i+1]=='0':
            st=i+1
            val=0; ok=True
            for k in range(8):
                idx=st+cpb//2+(k+1)*cpb
                if idx>=n: ok=False; break
                val |= (1 if b[idx]=='1' else 0)<<k
            si=st+cpb//2+9*cpb
            if ok and si<n and b[si]=='1':
                out.append(val); i=si+cpb//4; continue
        i+=1
    return out
for f in ['rtl_tx.txt','gl_tx.txt']:
    if os.path.exists(f):
        d=decode(f)
        print(f, '->', len(d), 'bytes:', [hex(x) for x in d])
PY
echo "########## DONE"
