# Tiny RV32IM + dot4 assembler (enough for the accel test programs).
# usage: python3 asm.py prog.s prog.txt      -> one 8-digit hex word per line ($readmemh format)
# Custom instructions (custom-0 opcode 0001011, R-type layout, funct7 = 0000000):
#   dot4  rd, rs1, rs2   funct3 = 000   rd = sum of 4 signed int8 products
#   dot4a rd, rs1, rs2   funct3 = 001   rd = rd + sum of 4 signed int8 products
import sys,re
def reg(s): s=s.strip(); assert s[0]=='x',s; r=int(s[1:]); assert 0<=r<32; return r
RT={'add':(0,0,0x33),'sub':(0,0x20,0x33),'sll':(1,0,0x33),'slt':(2,0,0x33),'xor':(4,0,0x33),'or':(6,0,0x33),'and':(7,0,0x33),
    'mul':(0,1,0x33),'mulh':(1,1,0x33),'mulhsu':(2,1,0x33),'mulhu':(3,1,0x33),'div':(4,1,0x33),'divu':(5,1,0x33),'rem':(6,1,0x33),'remu':(7,1,0x33),'dot4':(0,0,0x0b),'dot4a':(1,0,0x0b)}
IT={'addi':0,'slti':2,'xori':4,'ori':6,'andi':7}
SH={'slli':(1,0),'srli':(5,0),'srai':(5,0x20)}
LD={'lb':0,'lh':1,'lw':2,'lbu':4,'lhu':5}; ST={'sb':0,'sh':1,'sw':2}
BR={'beq':0,'bne':1,'blt':4,'bge':5,'bltu':6,'bgeu':7}
def num(s,lab): s=s.strip(); return lab[s] if s in lab else int(s,0)
def mem(s,lab):
    m=re.match(r'\s*(.*)\((x\d+)\)',s); return num(m[1] or '0',lab),reg(m[2])
def enc(op,a,pc,lab):
    if op in RT:
        f3,f7,opc=RT[op]; d,s1,s2=map(reg,a); return (f7<<25)|(s2<<20)|(s1<<15)|(f3<<12)|(d<<7)|opc
    if op in IT:
        d,s=reg(a[0]),reg(a[1]); i=num(a[2],lab); assert -2048<=i<2048,(op,a); return ((i&0xfff)<<20)|(s<<15)|(IT[op]<<12)|(d<<7)|0x13
    if op in SH:
        f3,f7=SH[op]; d,s=reg(a[0]),reg(a[1]); i=num(a[2],lab); assert 0<=i<32; return (f7<<25)|(i<<20)|(s<<15)|(f3<<12)|(d<<7)|0x13
    if op in LD:
        d=reg(a[0]); i,s=mem(a[1],lab); assert -2048<=i<2048; return ((i&0xfff)<<20)|(s<<15)|(LD[op]<<12)|(d<<7)|0x03
    if op in ST:
        b=reg(a[0]); i,s=mem(a[1],lab); assert -2048<=i<2048
        return (((i>>5)&0x7f)<<25)|(b<<20)|(s<<15)|(ST[op]<<12)|((i&31)<<7)|0x23
    if op=='lui': d=reg(a[0]); i=num(a[1],lab); assert 0<=i<(1<<20); return (i<<12)|(d<<7)|0x37
    if op in BR:
        s1,s2=reg(a[0]),reg(a[1]); o=lab[a[2]]-pc; assert -4096<=o<4096
        return (((o>>12)&1)<<31)|(((o>>5)&0x3f)<<25)|(s2<<20)|(s1<<15)|(BR[op]<<12)|(((o>>1)&0xf)<<8)|(((o>>11)&1)<<7)|0x63
    if op=='jal':
        d=reg(a[0]); o=lab[a[1]]-pc
        return (((o>>20)&1)<<31)|(((o>>1)&0x3ff)<<21)|(((o>>11)&1)<<20)|(((o>>12)&0xff)<<12)|(d<<7)|0x6f
    if op=='jalr': d=reg(a[0]); i,s=mem(a[1],lab); return ((i&0xfff)<<20)|(s<<15)|(d<<7)|0x67
    if op=='nop': return 0x13
    raise Exception('unknown op '+op)
def assemble(text):
    lines=[];lab={}
    for l in text.splitlines():
        l=l.split('#')[0].strip()
        if not l: continue
        if l.startswith('.equ'):
            _,n,v=l.replace(',',' ').split(); lab[n]=int(v,0); continue
        if l.startswith('.'): continue
        while re.match(r'^\w+:',l):
            n,l=l.split(':',1); lab[n.strip()]=4*len(lines); l=l.strip()
        if l: lines.append(l)
    out=[]
    for i,l in enumerate(lines):
        p=l.split(None,1); a=[x.strip() for x in p[1].split(',')] if len(p)>1 else []
        out.append(enc(p[0],a,4*i,lab))
    return out
if __name__=='__main__':
    w=assemble(open(sys.argv[1]).read())
    open(sys.argv[2],'w').write(''.join('%08x\n'%x for x in w)); print(sys.argv[2],len(w),'words')
