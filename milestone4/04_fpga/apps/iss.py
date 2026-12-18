# Minimal RV32I ISS to unit-test the routines of apps.s against Python references.
# Needs only Python 3 (no extra packages). Reads app_4b.hex (the program) and
# apps.lst (label addresses). Usage:  python3 iss.py          (full, ~3 min)
#                                     python3 iss.py quick    (~20 s)
import struct, random, sys, re, math
QUICK = len(sys.argv) > 1 and sys.argv[1] == 'quick'
M=0xffffffff
def sx(v,b): v&=(1<<b)-1; return v-(1<<b) if v>>(b-1) else v
class CPU:
    def __init__(s, binf, base=0x80000000):
        w=[int(l,16) for l in open(binf) if l.strip()]
        s.code=struct.pack('<%dI'%len(w),*w); s.base=base; s.x=[0]*32; s.mem={}; s.io={}
    def ld(s,a):
        if s.base<=a<s.base+len(s.code): return struct.unpack_from('<I',s.code,a-s.base)[0]
        if a>>12 in (0x40000,0x40001,0x40002,0x40003): return s.io.get(a,0)
        assert 0x84000000<=a<0x84004000, hex(a); return s.mem.get(a,0)
    def st(s,a,v):
        if a>>12 in (0x40000,0x40001): s.io[a]=v&M; return
        assert 0x84000000<=a<0x84004000, hex(a); s.mem[a]=v&M
    def run(s,pc,stop,maxn=10**6):
        x=s.x; n=0
        while pc!=stop:
            n+=1; assert n<maxn,'runaway'
            i=s.ld(pc); op=i&0x7f; rd=(i>>7)&31; f3=(i>>12)&7; r1=(i>>15)&31; r2=(i>>20)&31; f7=i>>25
            a=x[r1]; b=x[r2]; npc=pc+4; v=None
            if op==0x37: v=i&0xfffff000
            elif op==0x17: v=pc+(i&0xfffff000)
            elif op==0x6f:
                imm=sx(((i>>31)<<20)|(((i>>12)&0xff)<<12)|(((i>>20)&1)<<11)|(((i>>21)&0x3ff)<<1),21); v=pc+4; npc=pc+imm
            elif op==0x67: v=pc+4; npc=(a+sx(i>>20,12))&~1
            elif op==0x63:
                imm=sx(((i>>31)<<12)|(((i>>7)&1)<<11)|(((i>>25)&0x3f)<<5)|(((i>>8)&0xf)<<1),13)
                sa,sb=sx(a,32),sx(b,32)
                t={0:a==b,1:a!=b,4:sa<sb,5:sa>=sb,6:a<b,7:a>=b}[f3]
                if t: npc=pc+imm
            elif op==0x03: assert f3==2; v=s.ld((a+sx(i>>20,12))&M)
            elif op==0x23: assert f3==2; s.st((a+sx(((i>>25)<<5)|((i>>7)&31),12))&M,b)
            elif op in (0x13,0x33):
                if op==0x13: b=sx(i>>20,12)&M; sh=r2
                else: sh=b&31
                alt=(f7==0x20)
                if f3==0: v=a-b if (op==0x33 and alt) else a+b
                elif f3==1: v=a<<sh
                elif f3==2: v=int(sx(a,32)<sx(b,32))
                elif f3==3: v=int(a<b)
                elif f3==4: v=a^b
                elif f3==5: v=(sx(a,32)>>sh) if alt else a>>sh
                elif f3==6: v=a|b
                elif f3==7: v=a&b
            else: raise Exception('bad op %x at %x'%(i,pc))
            if v is not None and rd: x[rd]=v&M
            pc=npc&M
        return n
syms={}
for l in open('apps.lst'):
    m=re.match(r'^([0-9a-f]{8}) <(\w+)>:',l)
    if m: syms[m.group(2)]=int(m.group(1),16)
c=CPU('app_4b.hex')
# run the init part once (until main_loop) to fill the DMEM tables
c.x[2]=0; c.run(c.base, syms['main_loop'])
RET=0x80100000
def call(f,*args):
    for k,v in enumerate(args): c.x[10+k]=v&M
    c.x[1]=RET; c.x[2]=0x84004000
    n=c.run(syms[f],RET); return c.x[10],c.x[11],n
SEG=[0x3F,0x06,0x5B,0x4F,0x66,0x6D,0x7D,0x07,0x7F,0x6F]
def ref_disp(v,w):
    s=str(v).rjust(w); assert len(s)==w
    return [0x40 if ch=='-' else 0 if ch==' ' else SEG[int(ch)] for ch in reversed(s)]
def tdiv(a,b):
    q=abs(a)//abs(b); q=-q if (a<0)!=(b<0) else q; return q, a-q*b
err=0; worst={}
def chk(name,got,exp,info):
    global err
    if got!=exp:
        err+=1
        if err<20: print('FAIL',name,info,'got',got,'exp',exp)
rnd=random.Random(1)
# isqrt: full 0..70000 + random 32-bit + corners
vals=list(range(0,2001 if QUICK else 70001))+[rnd.getrandbits(32) for _ in range(500 if QUICK else 5000)]+[M,M-1,0x40000000,0x3fffffff,(1<<32)-(1<<17)]
for n in vals:
    r,_,k=call('isqrt',n); worst['isqrt']=max(worst.get('isqrt',0),k)
    chk('isqrt',r,math.isqrt(n),n)
# udivmod / sdivmod / mul32
for _ in range(2000 if QUICK else 20000):
    a=rnd.getrandbits(32); b=rnd.getrandbits(rnd.choice([4,9,16,32])) or 1
    q,r,k=call('udivmod',a,b); chk('udiv',(q,r),(a//b,a%b),(a,b)); worst['udivmod']=max(worst.get('udivmod',0),k)
    sa,sb=sx(a,32),sx(b,32)
    if not (sa==-2**31 and sb==-1):
        q,r,k=call('sdivmod',a,b); chk('sdiv',(sx(q,32),sx(r,32)),tdiv(sa,sb),(sa,sb))
    p,_,k=call('mul32',a,b); chk('mul',p,(a*b)&M,(a,b)); worst['mul32']=max(worst.get('mul32',0),k)
# calculator: compute() for operands in the 9-bit signed range
def compute(A,B,op):
    c.x[23]=A&M; c.x[24]=B&M; c.x[25]=op; call('compute')
    g=lambda o:c.mem.get(0x84000000+o,0)
    return sx(g(256),32),sx(g(260),32),g(264)
ops=0
edge=[-256,-255,-129,-128,-127,-10,-7,-2,-1,0,1,2,7,10,127,128,254,255]
pairs=[(a,b) for a in edge for b in edge]+[(rnd.randint(-256,255),rnd.randint(-256,255)) for _ in range(300 if QUICK else 6000)]
for A,B in pairs:
    for op in range(4):
        res,rem,e=compute(A,B,op); ops+=1
        if op==0: chk('add',res,A+B,(A,B))
        if op==1: chk('sub',res,A-B,(A,B))
        if op==2: chk('mul',res,A*B,(A,B))
        if op==3:
            if B==0: chk('div0',e,1,(A,B))
            else: chk('div',(res,rem,e),tdiv(A,B)+(0,),(A,B))
# display routine: every value that the apps can show
def disp(v,w):
    c.io.clear(); call('disp_signed',v,0x40001000,w)
    return [c.io.get(0x40001000+4*i,None) for i in range(w)]
for v in (range(-65280,65537,97) if QUICK else range(-65280,65537)):
    w=6; chk('disp6',disp(v,6),ref_disp(v,6),v)
for v in range(-256,257): chk('disp4',disp(v,4),ref_disp(v,4),v)
for v in range(0,512): chk('disp3',disp(v,3),ref_disp(v,3),v)
for v in range(0,23): chk('disp2',disp(v,2),ref_disp(v,2),v)
_,_,k=call('disp_signed',-65280,0x40001000,6); worst['disp6']=k
print('calc ops checked:',ops,' worst instr counts:',worst)
print('ERRORS:',err, '-> ALL PASS' if err==0 else '-> FAILED')
