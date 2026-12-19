# Builds the on-board MNIST demo (Stage 4a: stored test images).
#   programs/mnist_board.s / .mem   program for imem (one hex word per line)
#   programs/mnist_dmem.mem         16384 words = 64 KB for dmem: weights + 20 image records (flat, no @)
import numpy as np, runpy
A='/mnt/project-files/riscv/'; B=A+'board_mnist/'
asm=runpy.run_path(A+'accel/tools/asm.py')['assemble']
m=np.load(A+'accel/model/mnist_int8.npz'); W1,b1,W2,b2,S1=m['W1q'],m['b1q'],m['W2q'],m['b2q'],int(m['S1'])
B1,B2,H,OUT,W2A,W1A,REC=0x100,0x180,0x200,0x240,0x640,0x1000,0x8000
RECSZ=828                                    # 784 bytes x + 10 words expected out + 1 word label
def run(pix):
    x=pix>>1; a=W1@x+b1; h=np.clip(a>>S1,0,127); o=W2@h+b2; return x,o,int(o.argmax())
def words(bs): bs=list(bs)+[0]*(-len(bs)%4); return [sum((int(bs[i+j])&0xff)<<8*j for j in range(4)) for i in range(0,len(bs),4)]
mem=[0]*16384
def put(addr,ws):
    for i,w in enumerate(ws): mem[addr//4+i]=int(w)&0xffffffff
put(W1A,words(W1.flatten())); put(B1,b1); put(W2A,words(W2.flatten())); put(B2,b2)
order=sorted(range(20),key=lambda n:(int(m['vec_label'][n]),n))   # record k: digit k//2
labels=[]
for k,n in enumerate(order):
    x,o,d=run(m['vec_pix'][n].astype(np.int64)); assert d==int(m['vec_label'][n])
    put(REC+k*RECSZ,words(x)+list(o)+[d]); labels.append(d)
assert REC+20*RECSZ<=0x10000
open(B+'programs/mnist_dmem.mem','w').write(''.join('%08x\n'%w for w in mem))
open(B+'programs/labels.txt','w').write(' '.join(map(str,labels))+'\n')

def inner(v):
    s=[]
    if v=='base':
        for g in range(4):
            for j in range(4): s+=[f'        lb   x{5+j}, {4*g+j}(x20)',f'        lb   x{14+j}, {4*g+j}(x24)']
            for j in range(4): s+=[f'        mul  x{26+j}, x{5+j}, x{14+j}']
            for j in range(4): s+=[f'        add  x10, x10, x{26+j}']
    else:
        for g in range(4): s+=[f'        lw   x{5+g}, {4*g}(x20)         # 4 weights',f'        lw   x{14+g}, {4*g}(x24)         # 4 inputs']
        for g in range(4): s+=[f'        dot4a x10, x{5+g}, x{14+g}         # x10 += 4 MACs']
    return s
def infer(v,p):
    """one complete inference; image record pointer in x4; leaves the digit in x11"""
    return [f'# ======== {"dot4a accelerator" if v=="dot4a" else "plain RV32IM (lb, lb, mul, add)"} ========',
       f'{p}:   lui  x20, 0x1                # x20 = &W1[0][0] = 0x1000',
       f'        addi x21, x0, {B1:#x}          # x21 = &b1[0]',
       f'        addi x22, x0, {H:#x}          # x22 = &h[0]',
       f'        addi x23, x0, {H+32:#x}          # x23 = &h[32] (end)',
       f'{p}r1:  lw   x10, 0(x21)             # acc = b1[j]',
       f'        add  x24, x4, x0             # x24 = &x[0] of the chosen image',
       f'        addi x25, x4, 784            # x25 = &x[784] (end)',
       f'{p}k1:']+inner(v)+[
       '        addi x20, x20, 16',
       '        addi x24, x24, 16',
       f'        bne  x24, x25, {p}k1          # 49 times per neuron',
       f'        srai x10, x10, {S1}             # requantize: acc >> S1',
       f'        bge  x10, x0, {p}pos          # ReLU: negative -> 0',
       '        addi x10, x0, 0',
       f'{p}pos: addi x11, x0, 127',
       f'        blt  x10, x11, {p}ok          # saturate at 127',
       '        addi x10, x0, 127',
       f'{p}ok:  sb   x10, 0(x22)             # h[j] = int8',
       '        addi x21, x21, 4',
       '        addi x22, x22, 1',
       f'        bne  x22, x23, {p}r1',
       f'        addi x20, x0, {W2A:#x}          # x20 = &W2[0][0]',
       f'        addi x21, x0, {B2:#x}          # x21 = &b2[0]',
       f'        addi x22, x0, {OUT:#x}          # x22 = &out[0]',
       f'        addi x23, x0, {OUT+40:#x}          # x23 = &out[10] (end)',
       f'{p}r2:  lw   x10, 0(x21)             # acc = b2[i]',
       f'        addi x24, x0, {H:#x}          # x24 = &h[0]',
       f'        addi x25, x0, {H+32:#x}',
       f'{p}k2:']+inner(v)+[
       '        addi x20, x20, 16',
       '        addi x24, x24, 16',
       f'        bne  x24, x25, {p}k2          # 2 times per neuron',
       '        sw   x10, 0(x22)             # out[i]',
       '        addi x21, x21, 4',
       '        addi x22, x22, 4',
       f'        bne  x22, x23, {p}r2',
       f'        jal  x0, argmax']
s=['# On-board MNIST demo for the Basys 3 SoC (Stage 4a: stored test images).',
   '# SW[4:0] = image number 0..19 (record k holds a handwritten digit k/2), SW15 = 1 use dot4a, 0 plain RV32IM.',
   '# 7-seg: [image tens][image ones][true label][PREDICTED digit]. Hold btnU: inference time in microseconds (decimal).',
   '# LEDs: LED0..9 = predicted digit (one-hot), LED13 = mode (SW15), LED14 = toggles after every inference,',
   '#       LED15 = all 10 outputs match the Python model bit for bit.',
   '# Register plan: x30 = I/O base, x1 = heartbeat, x2 = start/elapsed cycles, x3 = mode, x4 = &record, x18 = image no.',
   f'# dmem (64 KB): b1 {B1:#x}, b2 {B2:#x}, h {H:#x}, out {OUT:#x}, W2 {W2A:#x}, W1 {W1A:#x}, records {REC:#x} + n*{RECSZ}',
   f'#   record = x[784 bytes] | expected out[10 words] at +784 | label word at +824',
   'main:   lui  x30, 0x80000            # x30 = 0x8000_0000 (I/O base)',
   '        addi x1, x0, 0               # heartbeat = 0',
   'loop:   lw   x31, 4(x30)             # x31 = switches',
   '        srli x3, x31, 15             # x3 = SW15 = mode',
   '        andi x18, x31, 31            # SW[4:0]',
   '        addi x5, x0, 20',
   '        remu x18, x18, x5            # image number 0..19 (20..31 wrap around)',
   f'        addi x5, x0, {RECSZ}',
   '        mul  x4, x18, x5             # offset = n * 828',
   '        lui  x5, 0x8                 # 0x8000 = first record',
   '        add  x4, x4, x5              # x4 = &record[n]',
   '        lw   x2, 16(x30)             # t0 = CYCLES',
   '        bne  x3, x0, acc             # SW15 = 1 -> accelerator version']
s+=infer('base','sw_')+infer('dot4a','acc')+[
   '# ======== argmax ========',
   f'argmax: addi x5, x0, {OUT:#x}',
   '        lw   x10, 0(x5)              # best = out[0]',
   '        addi x11, x0, 0              # digit = 0',
   '        addi x12, x0, 1              # i = 1',
   '        addi x13, x0, 10',
   'amax:   addi x5, x5, 4',
   '        lw   x6, 0(x5)',
   '        bge  x10, x6, anext          # keep the first maximum',
   '        add  x10, x6, x0',
   '        add  x11, x12, x0',
   'anext:  addi x12, x12, 1',
   '        bne  x12, x13, amax',
   '        lw   x5, 16(x30)             # t1 = CYCLES',
   '        sub  x2, x5, x2              # x2 = cycles for this inference',
   '# ======== compare out[0..9] with the Python model (stored in the record) ========',
   f'        addi x5, x0, {OUT:#x}           # &out[0]',
   '        addi x6, x4, 784             # &expected[0]',
   '        addi x7, x0, 1               # ok = 1',
   '        addi x12, x0, 10',
   'chk:    lw   x8, 0(x5)',
   '        lw   x13, 0(x6)',
   '        beq  x8, x13, chkok',
   '        addi x7, x0, 0               # mismatch -> ok = 0',
   'chkok:  addi x5, x5, 4',
   '        addi x6, x6, 4',
   '        addi x12, x12, -1',
   '        bne  x12, x0, chk',
   '# ======== LEDs ========',
   '        addi x5, x0, 1',
   '        sll  x5, x5, x11             # one-hot predicted digit on LED0..9',
   '        slli x6, x7, 15',
   '        or   x5, x5, x6              # LED15 = ok',
   '        xori x1, x1, 1               # toggle heartbeat',
   '        slli x6, x1, 14',
   '        or   x5, x5, x6              # LED14 = heartbeat',
   '        slli x6, x3, 13',
   '        or   x5, x5, x6              # LED13 = mode',
   '        sw   x5, 0(x30)',
   '# ======== 7-segment ========',
   '        addi x6, x0, 10',
   '        lw   x5, 12(x30)             # buttons {D,R,L,U}',
   '        andi x5, x5, 1',
   '        bne  x5, x0, showt           # btnU held -> show the time',
   '        divu x7, x18, x6             # image tens',
   '        remu x8, x18, x6             # image ones',
   '        slli x12, x7, 12',
   '        slli x8, x8, 8',
   '        or   x12, x12, x8',
   '        lw   x8, 824(x4)             # true label',
   '        slli x8, x8, 4',
   '        or   x12, x12, x8',
   '        or   x12, x12, x11           # predicted digit',
   '        jal  x0, seg',
   'showt:  addi x5, x0, 25',
   '        divu x8, x2, x5              # microseconds = cycles / 25 (25 MHz clock)',
   '        addi x12, x0, 0              # BCD result',
   '        addi x13, x0, 0              # shift = 0, 4, 8, 12',
   '        addi x14, x0, 16',
   'bcd:    remu x7, x8, x6              # lowest decimal digit',
   '        divu x8, x8, x6',
   '        sll  x7, x7, x13',
   '        or   x12, x12, x7',
   '        addi x13, x13, 4',
   '        bne  x13, x14, bcd',
   'seg:    sw   x12, 8(x30)             # 7-seg',
   '        jal  x0, loop']
t='\n'.join(s)+'\n'; open(B+'programs/mnist_board.s','w').write(t)
w=asm(t); assert len(w)<=1024
open(B+'programs/mnist_board.mem','w').write(''.join('%08x\n'%x for x in w)); print('program',len(w),'words; labels',labels)
