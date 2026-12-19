# Generates programs/test4a_dot4.s and programs/test4b_dot4a.s (+ .txt hex).
# Expected values come from the Python golden model dot4() below, so the comments are exact.
import sys,runpy
A='/mnt/project-files/riscv/accel/'
asm=runpy.run_path(A+'tools/asm.py')['assemble']
def s8(v): v&=0xff; return v-256 if v>127 else v
def dot4(a,b,acc=0): return (acc+sum(s8(a>>8*i)*s8(b>>8*i) for i in range(4)))&0xffffffff
def pack(*bs): return sum((x&0xff)<<8*i for i,x in enumerate(bs))
def sx(v): v&=0xffffffff; return v-(1<<32) if v>>31 else v
def li(r,v,cmt=''):
    v&=0xffffffff; c=f'  # {r} = 0x{v:08X}' + (f'  {cmt}' if cmt else '')
    lo=sx(v)&0xfff; lo=lo-4096 if lo>2047 else lo; hi=((v-lo)>>12)&0xfffff
    if hi==0: return [f'        addi {r}, x0, {lo}'.ljust(34)+c]
    out=[f'        lui  {r}, 0x{hi:05X}'.ljust(34)+c]
    if lo: out.append(f'        addi {r}, {r}, {lo}')
    return out
def bytestr(v): return '['+', '.join(str(s8(v>>8*i)) for i in range(4))+']'
def emit(name,head,body):
    L=[f'# {name}']+head+['main:']+body+[
    '# --- all passed',
    'done:   addi x10, x0, 25',
    '        sw   x10, 100(x0)        # mem[100] = 25 -> "Simulation succeeded"',
    'loop:   beq  x0, x0, loop',
    'fail:   sw   x31, 104(x0)        # address 104 -> "Simulation failed", WriteData = test number',
    'floop:  beq  x0, x0, floop']
    s='\n'.join(L)+'\n'; open(A+f'programs/{name}.s','w').write(s)
    w=asm(s); open(A+f'programs/{name}.txt','w').write(''.join('%08x\n'%x for x in w)); print(name,len(w),'words'); assert len(w)<=256
HEAD=['# PASS: stores 25 to address 100.  FAIL: stores the failing test number (x31) to address 104.',
      '# Bytes are listed low byte first: [byte0, byte1, byte2, byte3], each a signed int8.']
# ---------------- test4a: dot4 ----------------
b=['        addi x6, x0, 0                # x6 = 0, so a core without dot4 fails test 1 cleanly']
def t(n,txt): b.extend(['# --- test %d: %s'%(n,txt),f'        addi x31, x0, {n}'])
def chk(rd,rs1,rs2,a,bb,acc=0,op='dot4',regs=('x1','x2'),exp_reg='x7'):
    e=dot4(a,bb,acc if op=='dot4a' else 0)
    b.extend(li(regs[0],a,bytestr(a))); b.extend(li(regs[1],bb,bytestr(bb)))
    b.extend(li(exp_reg,e,f'expected {sx(e)}'))
    b.append(f'        {op} {rd}, {rs1}, {rs2}'); b.append(f'        bne  {rd}, {exp_reg}, fail'); return e
cases=[(1,'basic: 1*5 + 2*6 + 3*7 + 4*8 = 70',pack(1,2,3,4),pack(5,6,7,8)),
 (2,'mixed signs',pack(-1,-2,3,-4),pack(10,-20,-30,40)),
 (3,'one negative product must be sign-extended into the sum',pack(1,0,0,0),pack(-1,0,0,0)),
 (4,'(-1)*(-1) in every lane = 4  (unsigned bytes would give 260100)',0xFFFFFFFF,0xFFFFFFFF),
 (5,'extremes: -128*127 in every lane',pack(-128,-128,-128,-128),pack(127,127,127,127)),
 (6,'extremes: -128*-128 in every lane = 65536 (needs more than 16 bits)',0x80808080,0x80808080),
 (7,'lanes must line up: byte0 of rs1 only meets byte0 of rs2',pack(1,0,0,0),pack(0,0,0,1))]
for n,txt,a,bb in cases:
    t(n,txt); e=chk('x6','x1','x2',a,bb); b[-1]+= ''
    b[-2]+=f'      # x6 = {sx(e)}'
t(8,'forwarding INTO dot4: rs1 from Memory, rs2 from Writeback')
b+= ['        addi x8, x0, 3                # x8 = [3, 0, 0, 0]',
     '        addi x9, x0, 5                # x9 = [5, 0, 0, 0]',
     '        dot4 x6, x9, x8               # x6 = 15   (x9 from Memory, x8 from Writeback)',
     '        dot4 x7, x6, x6               # x7 = 225  (x6 from Memory = the dot4 result)',
     '        addi x5, x0, 225',
     '        bne  x7, x5, fail']
t(9,'load-use: lw then dot4 right away (1-cycle stall, then forward from Writeback)')
b+=li('x1',pack(1,2,3,4),bytestr(pack(1,2,3,4)))+['        sw   x1, 96(x0)               # mem[96] = x1 (address 96 is ignored by the testbench)',
     '        lw   x2, 96(x0)',
     '        dot4 x6, x2, x2               # 1+4+9+16 = 30',
     '        addi x7, x0, 30',
     '        bne  x6, x7, fail']
t(10,'rd = x0 must stay 0')
b+=['        dot4 x0, x2, x2',
    '        bne  x0, x0, fail',
    '        add  x6, x2, x0               # normal ALU result after a dot4 (result mux back to ALU)',
    '        bne  x6, x2, fail']
emit('test4a_dot4',HEAD+['# Tests the custom instruction dot4 rd, rs1, rs2 (opcode custom-0 = 0001011, funct3 = 000).',
     '# rd = rs1.byte0*rs2.byte0 + rs1.byte1*rs2.byte1 + rs1.byte2*rs2.byte2 + rs1.byte3*rs2.byte3'],b)
# ---------------- test4b: dot4a ----------------
b=['        addi x10, x0, 1000            # x10 = 1000, written long before test 1, so test 1 reads it',
   '                                      # from the 3rd register-file port (no forwarding)',
   '        addi x11, x0, 0               # clear the other registers the tests use',
   '        addi x12, x0, 0',
   '        addi x13, x0, 0',
   '        addi x14, x0, 0',
   '        addi x15, x0, 0']
A0,B0=pack(1,2,3,4),pack(5,6,7,8)
b+=li('x1',A0,bytestr(A0)+'  (same as test 1 of test4a)')+li('x2',B0,bytestr(B0)+'  -> dot4(x1,x2) = 70')
t(1,'accumulate: 1000 + 70 = 1070 (old rd from the register file, port 3)')
b+=['        dot4a x10, x1, x2             # x10 = 1000 + 70 = 1070','        addi x7, x0, 1070','        bne  x10, x7, fail']
t(2,'negative accumulator and negative products: -5 + (-220) = -225')
a2,b2=pack(-1,-2,3,-4),pack(10,-20,-30,40)
b+=li('x3',a2,bytestr(a2))+li('x4',b2,bytestr(b2))+['        addi x11, x0, -5','        dot4a x11, x3, x4             # x11 = -5 + (-220) = -225','        addi x7, x0, -225','        bne  x11, x7, fail']
t(3,'back-to-back chain: old rd forwarded from Memory (ForwardCE = 10)')
b+=['        addi x12, x0, 0','        dot4a x12, x1, x2             # 70','        dot4a x12, x1, x2             # 140  (x12 from Memory)','        dot4a x12, x1, x2             # 210  (x12 from Memory)','        dot4a x12, x1, x2             # 280  (x12 from Memory)','        addi x7, x0, 280','        bne  x12, x7, fail']
t(4,'old rd forwarded from Writeback (ForwardCE = 01)')
b+=['        addi x13, x0, 30','        addi x5, x0, 0                # one instruction in between','        dot4a x13, x1, x2             # x13 = 30 + 70 = 100  (x13 from Writeback)','        addi x7, x0, 100','        bne  x13, x7, fail']
t(5,'load-use on the ACCUMULATOR: lw rd, then dot4a rd right away (must stall)')
b+=['        sw   x13, 96(x0)              # mem[96] = 100','        lw   x14, 96(x0)              # x14 = 100','        dot4a x14, x1, x2             # x14 = 100 + 70 = 170','        addi x7, x0, 170','        bne  x14, x7, fail']
t(6,'plain dot4 (funct3 = 000) must NOT accumulate')
b+=['        dot4 x14, x1, x2              # x14 = 70, old value 170 ignored','        addi x7, x0, 70','        bne  x14, x7, fail']
t(7,'rd = rs1: x15 is both a source vector and the accumulator')
e=dot4(A0,B0,A0)
b+=['        add  x15, x1, x0              # x15 = 0x04030201 = 67305985','        dot4a x15, x15, x2            # x15 = 67305985 + dot4(x15, x2) = 67305985 + 70']+li('x7',e,f'expected {e}')+['        bne  x15, x7, fail']
t(8,'rd = x0 must stay 0')
b+=['        dot4a x0, x1, x2','        bne  x0, x0, fail']
emit('test4b_dot4a',HEAD+['# Tests dot4a rd, rs1, rs2 (custom-0, funct3 = 001): rd = rd + dot4(rs1, rs2).',
     '# The old rd is a THIRD source operand: 3rd register-file read port + forwarding path C.'],b)
