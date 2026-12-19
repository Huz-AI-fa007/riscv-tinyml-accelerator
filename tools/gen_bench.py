# Builds the MNIST benchmark: one program per variant + data files for $readmemh.
#   bench/mnist_base.s/.txt   plain RV32IM   (lb, lb, mul, add  per MAC)
#   bench/mnist_dot4.s/.txt   Step A         (lw, lw, dot4, add per 4 MACs)
#   bench/mnist_dot4a.s/.txt  Step B         (lw, lw, dot4a     per 4 MACs)
#   bench/mnist_weights.txt   W1, b1, W2, b2 (same for every image)
#   bench/img_<digit>_<n>.txt one test image + its expected outputs (20 files)
import numpy as np, runpy
A='/mnt/project-files/riscv/accel/'
asm=runpy.run_path(A+'tools/asm.py')['assemble']
m=np.load(A+'model/mnist_int8.npz'); W1,b1,W2,b2,S1=m['W1q'],m['b1q'],m['W2q'],m['b2q'],int(m['S1'])
# ---------------- memory map (byte addresses) ----------------
MAP=dict(MARK_START=0x0F0,MARK_L1=0x0F4,MARK_END=0x0F8,DIGIT=0x0FC,B1=0x100,B2=0x180,EXP=0x1C0,EXPD=0x1E8,
         H=0x200,OUT=0x240,X=0x300,W2=0x640,W1=0x1000)
def run(pix):
    x=pix>>1; a=W1@x+b1; h=np.clip(a>>S1,0,127); o=W2@h+b2; return x,a,h,o,int(o.argmax())
# ---------------- data files ----------------
def words(bs): bs=list(bs)+[0]*(-len(bs)%4); return [sum((bs[i+j]&0xff)<<8*j for j in range(4)) for i in range(0,len(bs),4)]
def block(addr,ws): return ['@%x'%(addr//4)]+['%08x'%(w&0xffffffff) for w in ws]
L=['// MNIST 784-32-10 int8 weights for dmem ($readmemh, @ = word address)']
L+=block(MAP['W1'],words(W1.flatten()))+block(MAP['B1'],b1)+block(MAP['W2'],words(W2.flatten()))+block(MAP['B2'],b2)
open(A+'bench/mnist_weights.txt','w').write('\n'.join(L)+'\n')
for n,(pix,lab) in enumerate(zip(m['vec_pix'],m['vec_label'])):
    x,a,h,o,d=run(pix.astype(np.int64)); assert d==lab
    L=[f'// MNIST test image (label {lab}): x = pixel>>1 at 0x300, expected outputs at 0x1C0, expected digit at 0x1E8']
    L+=block(MAP['X'],words(x))+block(MAP['EXP'],list(o)+[d])
    open(A+f'bench/img_{lab}_{n%2}.txt','w').write('\n'.join(L)+'\n')
# ---------------- programs ----------------
def inner(v,acc):
    """16 bytes of one row: W pointer x20, x pointer x24, accumulator `acc`."""
    s=[]
    if v=='base':
        for g in range(4):                                      # 4 groups of 4 bytes
            for j in range(4):
                s+=[f'        lb   x{5+j}, {4*g+j}(x20)        # W byte',f'        lb   x{14+j}, {4*g+j}(x24)        # x byte']
            for j in range(4): s+=[f'        mul  x{26+j}, x{5+j}, x{14+j}']
            for j in range(4): s+=[f'        add  {acc}, {acc}, x{26+j}']
    else:
        for g in range(4): s+=[f'        lw   x{5+g}, {4*g}(x20)         # 4 weights',f'        lw   x{14+g}, {4*g}(x24)         # 4 inputs']
        if v=='dot4':
            for g in range(4): s+=[f'        dot4 x{26+g}, x{5+g}, x{14+g}']
            for g in range(4): s+=[f'        add  {acc}, {acc}, x{26+g}']
        else:
            for g in range(4): s+=[f'        dot4a {acc}, x{5+g}, x{14+g}         # {acc} += 4 MACs']
    return s
def prog(v):
    title={'base':'plain RV32IM (lb/lb/mul/add per multiply-accumulate)','dot4':'Step A: dot4 + add (4 MACs per dot4)','dot4a':'Step B: dot4a (4 MACs + accumulate per instruction)'}[v]
    s=[f'# MNIST 784-32-10 int8 inference, {title}',
       '# Data (dmem, preloaded by $readmemh): see the memory map in ACCEL_GUIDE section C.2.',
       f'# Layer 1: h[j] = clamp((b1[j] + sum W1[j][k]*x[k]) >> {S1}, 0, 127)   j = 0..31, k = 0..783',
       '# Layer 2: out[i] = b2[i] + sum W2[i][j]*h[j]                          i = 0..9,  j = 0..31',
       '# Then digit = argmax(out). Markers for tb_bench: sw to 0xF0 = start, 0xF4 = layer 1 done, 0xF8 = end, 0xFC = digit.',
       '# PASS: 25 -> address 100.  FAIL: x31 -> address 104 (1..10 = wrong out[x31-1], 11 = wrong digit).',
       'main:   lui  x20, 0x1                # x20 = 0x1000 = &W1[0][0]',
       '        addi x21, x0, 0x100          # x21 = &b1[0]',
       '        addi x22, x0, 0x200          # x22 = &h[0]',
       '        addi x23, x0, 0x220          # x23 = &h[32] (end)',
       '        sw   x0, 0xF0(x0)            # START marker',
       '# ======== layer 1: 32 neurons x 784 inputs ========',
       'l1row:  lw   x10, 0(x21)             # acc = b1[j]',
       '        addi x24, x0, 0x300          # x24 = &x[0]',
       '        addi x25, x0, 0x610          # x25 = &x[784] (end)',
       'l1k:']+inner(v,'x10')+[
       '        addi x20, x20, 16',
       '        addi x24, x24, 16',
       '        bne  x24, x25, l1k           # 49 times per neuron',
       f'        srai x10, x10, {S1}             # requantize: acc >> S1',
       '        bge  x10, x0, l1pos          # ReLU: negative -> 0',
       '        addi x10, x0, 0',
       'l1pos:  addi x11, x0, 127',
       '        blt  x10, x11, l1ok          # saturate at 127',
       '        addi x10, x0, 127',
       'l1ok:   sb   x10, 0(x22)             # h[j] = int8',
       '        addi x21, x21, 4',
       '        addi x22, x22, 1',
       '        bne  x22, x23, l1row',
       '        sw   x0, 0xF4(x0)            # LAYER-1-DONE marker',
       '# ======== layer 2: 10 neurons x 32 inputs ========',
       '        addi x20, x0, 0x640          # x20 = &W2[0][0]',
       '        addi x21, x0, 0x180          # x21 = &b2[0]',
       '        addi x22, x0, 0x240          # x22 = &out[0]',
       '        addi x23, x0, 0x268          # x23 = &out[10] (end)',
       'l2row:  lw   x10, 0(x21)             # acc = b2[i]',
       '        addi x24, x0, 0x200          # x24 = &h[0]',
       '        addi x25, x0, 0x220',
       'l2k:']+inner(v,'x10')+[
       '        addi x20, x20, 16',
       '        addi x24, x24, 16',
       '        bne  x24, x25, l2k           # 2 times per neuron',
       '        sw   x10, 0(x22)             # out[i]',
       '        addi x21, x21, 4',
       '        addi x22, x22, 4',
       '        bne  x22, x23, l2row',
       '# ======== argmax ========',
       '        addi x5, x0, 0x240',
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
       '        sw   x11, 0xFC(x0)           # DIGIT (testbench prints it)',
       '        sw   x0, 0xF8(x0)            # END marker',
       '# ======== self-check against the Python golden model ========',
       '        addi x5, x0, 0x240           # &out[0]',
       '        addi x6, x0, 0x1C0           # &expected[0]',
       '        addi x31, x0, 1',
       'chk:    lw   x7, 0(x5)',
       '        lw   x8, 0(x6)',
       '        bne  x7, x8, fail',
       '        addi x5, x5, 4',
       '        addi x6, x6, 4',
       '        addi x31, x31, 1',
       '        addi x9, x0, 11',
       '        bne  x31, x9, chk',
       '        lw   x8, 0x1E8(x0)           # expected digit',
       '        bne  x11, x8, fail',
       'done:   addi x10, x0, 25',
       '        sw   x10, 100(x0)',
       'loop:   beq  x0, x0, loop',
       'fail:   sw   x31, 104(x0)',
       'floop:  beq  x0, x0, floop']
    t='\n'.join(s)+'\n'; open(A+f'bench/mnist_{v}.s','w').write(t)
    w=asm(t); assert len(w)<=256; open(A+f'bench/mnist_{v}.txt','w').write(''.join('%08x\n'%x for x in w)); print(v,len(w),'words')
for v in ['base','dot4','dot4a']: prog(v)
