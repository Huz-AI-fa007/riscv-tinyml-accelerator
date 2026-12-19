# Makes the test data for sim/tb_uart.sv:
#   sim/tb_images.mem    3 images x 784 bytes (x = pixel >> 1), one hex byte per line
#   sim/tb_expected.mem  3 x 11 words: out[0..9] then the predicted digit, from the PC model
# image 0: MNIST test image of an 8 | image 1: a "4" drawn by a script through draw_digit.py's to_mnist()
# image 2: MNIST test image of a 3 (run in plain RV32IM mode)
import sys, numpy as np
U='/mnt/project-files/riscv/uart/'
sys.path.insert(0,U+'pc'); import draw_digit as D
def first(label): return int(np.where(D.M['vec_label']==label)[0][0])
c=np.zeros((280,280))
for (a,b),(e,f) in zip([(180,240),(180,40),(70,170),(220,170)][:-1],[(180,240),(180,40),(70,170),(220,170)][1:]): D.paint(c,a,b,e,f)
imgs=[D.M['vec_pix'][first(8)]>>1, D.to_mnist(c)>>1, D.M['vec_pix'][first(3)]>>1]
ex=[]
for x in imgs:
    out,d=D.run_model(x); ex+=[int(v)&0xffffffff for v in out]+[d]; print('expected digit',d,'outputs',list(out))
open(U+'sim/tb_images.mem','w').write(''.join('%02x\n'%int(v) for x in imgs for v in x))
open(U+'sim/tb_expected.mem','w').write(''.join('%08x\n'%v for v in ex))
