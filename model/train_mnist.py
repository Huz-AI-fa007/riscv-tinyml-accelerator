# Trains the demo network on the PC: MNIST 28x28 -> 784 -> 32 (ReLU) -> 10, then quantizes
# it to int8 EXACTLY the way the RISC-V core runs it (integer math only):
#   x[k]   = pixel[k] >> 1                       (0..127, int8)
#   acc1   = b1[j] + sum_k W1[j][k] * x[k]       (int32, W1 int8)    <- dot4 / dot4a do this
#   h[j]   = clamp(acc1 >> S1, 0, 127)           (ReLU + requantize to int8, S1 = shift)
#   out[i] = b2[i] + sum_j W2[i][j] * h[j]       (int32, W2 int8)
#   digit  = argmax(out)
# usage: python3 train_mnist.py <folder with the 4 MNIST .gz files>
import numpy as np, gzip, json, sys
from sklearn.neural_network import MLPClassifier
src=sys.argv[1] if len(sys.argv)>1 else '/tmp/mnist'
out='/mnt/project-files/riscv/accel/model/'
def imgs(f): return np.frombuffer(gzip.open(f'{src}/{f}').read(),np.uint8,offset=16).reshape(-1,784).astype(np.int64)
def labs(f): return np.frombuffer(gzip.open(f'{src}/{f}').read(),np.uint8,offset=8).astype(np.int64)
Ptr,ytr=imgs('train-images-idx3-ubyte.gz'),labs('train-labels-idx1-ubyte.gz')
Pte,yte=imgs('t10k-images-idx3-ubyte.gz'),labs('t10k-labels-idx1-ubyte.gz')
Xtr,Xte=(Ptr>>1)/127.0,(Pte>>1)/127.0             # train on exactly the int8 inputs the core sees
clf=MLPClassifier(hidden_layer_sizes=(32,),activation='relu',alpha=1e-4,max_iter=40,random_state=0,
                  early_stopping=True,n_iter_no_change=5).fit(Xtr,ytr)
print('float test accuracy %.4f'%clf.score(Xte,yte))
W1,W2=clf.coefs_[0].T,clf.coefs_[1].T             # W1: 32 x 784, W2: 10 x 32 (one row per output neuron)
b1,b2=clf.intercepts_
sx=1/127
s1=np.abs(W1).max()/127; W1q=np.round(W1/s1).astype(np.int64); b1q=np.round(b1/(s1*sx)).astype(np.int64)
acc=(Ptr>>1)@W1q.T+b1q
S1=max(0,int(np.ceil(np.log2(np.percentile(np.maximum(acc,0),99.9)/127))))
sh=s1*sx*2**S1
s2=np.abs(W2).max()/127; W2q=np.round(W2/s2).astype(np.int64); b2q=np.round(b2/(s2*sh)).astype(np.int64)
def run(P):
    a=(P>>1)@W1q.T+b1q; h=np.clip(a>>S1,0,127); return a,h,h@W2q.T+b2q
_,_,o=run(Pte); acc8=(o.argmax(1)==yte).mean()
print('int8 test accuracy  %.4f   S1=%d'%(acc8,S1))
# 20 test vectors: the first 2 test images of each digit that the int8 model gets right
vec=[]
for d in range(10):
    idx=[i for i in np.where(yte==d)[0] if o[i].argmax()==d][:2]; vec+=idx
np.savez(out+'mnist_int8.npz',W1q=W1q,b1q=b1q,W2q=W2q,b2q=b2q,S1=S1,vec_idx=np.array(vec),
         vec_pix=Pte[vec],vec_label=yte[vec])
json.dump({'float_test_acc':float(clf.score(Xte,yte)),'int8_test_acc':float(acc8),'S1':S1,
           'W1_bytes':int(W1q.size),'W2_bytes':int(W2q.size),'vec_mnist_test_index':[int(i) for i in vec]},
          open(out+'model_info.json','w'),indent=1)
