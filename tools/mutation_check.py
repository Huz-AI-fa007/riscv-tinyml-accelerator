import subprocess,shutil,os,sys
P='/mnt/project-files/riscv/'
tests=[P+'accel/programs/test4a_dot4.txt',P+'accel/programs/test4b_dot4a.txt',P+'rv32m/programs/test3a_mul.txt',P+'pipeline/programs/riscvtest.txt',P+'rv32i-tests/test2_branch_jump.txt']
M=[('unsigned bytes','dot4.sv','logic signed [7:0]  a0','logic        [7:0]  a0'),
   ('acc + products in one unsigned expression','dot4.sv','assign y   = sum + (acc_en ? acc : 32\'b0);','assign y = (acc_en ? acc : 32\'b0) + {16\'b0,p0} + {16\'b0,p1} + {16\'b0,p2} + {16\'b0,p3};'),
   ('sum only 16 bits','dot4.sv','logic signed [31:0] sum;','logic signed [15:0] sum;'),
   ('no maindec row','maindec.sv',"    7'b0001011: controls","    7'b1111111: controls"),
   ('result-mux select swapped','datapath.sv','{DotE, MulDivE}','{MulDivE, DotE}'),
   ('no ForwardCE (acc always from regfile)','datapath.sv','mux3 #(32) fcemux(RD4E, ResultW, ALUResultM, ForwardCE, AccE);','assign AccE = RD4E;'),
   ('ForwardCE only from Memory','hazard.sv',"      else if ((RdE == RdW) & RegWriteW) ForwardCE = 2'b01;\n",""),
   ('load-use misses the accumulator','hazard.sv','| (AccD & (RdD == RdE))',''),
   ('3rd read port reads rs2 instead of rd','datapath.sv','RdW, RdD, ResultW','RdW, Rs2D, ResultW'),
   ]
for name,f,a,b in M:
    shutil.rmtree('mut',ignore_errors=True); shutil.copytree('refB','mut')
    s=open('mut/'+f).read(); assert s.count(a)==1,name; open('mut/'+f,'w').write(s.replace(a,b))
    res=[]
    for t in tests:
        o=subprocess.run(['./run.sh','mut','tb.sv',t],capture_output=True,text=True).stdout
        if 'succeeded' in o: res.append('pass')
        elif 'addr 104' in o: res.append('fail '+o.split('data ')[1].split()[0])
        else: res.append('??'+o.strip().splitlines()[-1][:40])
    print(name,'|',' | '.join(res))
