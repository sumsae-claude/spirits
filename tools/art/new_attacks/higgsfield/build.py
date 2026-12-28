"""힉스필드 영상 → 게임 공격 시트. 칸마다 몸 둘레만 잘라 담고, 놓을 자리는 칸별 좌표(body/drop)로 적는다.
실행: python3 tools/art/new_attacks/higgsfield/build.py . <출력 폴더> [leaf_cut|thorn_lance|gale_glide|leaf_storm|gale_storm ...]"""
import sys,json,os,cv2,numpy as np
from concurrent.futures import ProcessPoolExecutor
from keyer import read,key,glow,shade,SRC
REPO,OUT=sys.argv[1].rstrip('/')+'/',sys.argv[2].rstrip('/')+'/'
SZ=json.load(open(REPO+'docs/spirit_size_tiers.json'))['정령']
G=55.;REACH=328.
def seq(*p):                            # (시작 칸, 끝 칸, 한 칸에 넘기는 양)
    o=[]
    for a,b,s in p:o+=list(np.arange(a,b,s) if b>a else np.arange(a,b,-s))
    return [int(round(v)) for v in o]
class Q:                                # 메모리를 아끼려고 8비트로 두고 쓸 때만 푼다
    def __init__(s,a,k=1.):s.a,s.k=a,k
    shape=property(lambda s:s.a.shape)
    def __getitem__(s,i):return s.a[i].astype(np.float32)*(s.k/255)
    def __mul__(s,k):return Q((s.a*k+.5).astype(np.uint8) if isinstance(k,np.ndarray) else s.a,s.k*(1 if isinstance(k,np.ndarray) else k))
class Clip:
    def __init__(s,p,body,sh=False):
        s.f=read(p);s.b=body;s.c={};s.sh=sh;s.bg=np.median(s.f[0][:12].reshape(-1,3),0).astype(np.float32)/255 if sh else None   # sh: 바닥 그림자 지우기
    def __getitem__(s,n):
        n=min(n,len(s.f)-1)
        if n not in s.c:s.c[n]=((glow(s.f[n]) if s.b=='glow' else (lambda q:shade(q,s.f[n],s.bg) if s.sh else q)(key(s.f[n],s.b,bg=s.bg)))*255+.5).astype(np.uint8)
        return Q(s.c[n])
def box(q,t=.02,pad=2):
    m=q[...,3]>t;y,x=np.nonzero(m.any(1))[0],np.nonzero(m.any(0))[0]
    if not len(x):return None
    return max(x[0]-pad,0),max(y[0]-pad,0),min(x[-1]+pad+1,q.shape[1]),min(y[-1]+pad+1,q.shape[0])
def save(cells,p):
    h,w=cells[0].shape[:2];n=len(cells);a=np.zeros(((n+4)//5*h,5*w,4),np.float32)
    for k,c in enumerate(cells):a[k//5*h:k//5*h+h,k%5*w:k%5*w+w]=c
    al=a[...,3:];rgb=np.where(al>1e-3,a[...,:3]/np.maximum(al,1e-3),0)
    from PIL import Image
    Image.fromarray((np.dstack([rgb,al]).clip(0,1)*255+.5).astype(np.uint8)).save(p,quality=92,method=4,alpha_quality=95)
    print(p,a.shape,os.path.getsize(p)//1024,'KB',flush=True)
def tone(i,q):                          # 전투창 대기 그림과 색을 맞추는 채널별 배율
    from PIL import Image
    m=np.asarray(Image.open(REPO+f'assets/spirit_previews/{i}/duel_idle.webp').convert('RGBA')).astype(np.float32)/255;q=q[:]
    f=lambda a:a[...,:3][a[...,3]>.95].mean(0)
    g=f(m)/f(q);print(i,'색 배율',g.round(3),flush=True);return np.append(g**(.4 if i=='galemouse' else 1),1).astype(np.float32)
def body(L,D,p,tn=1.):
    """L=[(RGBA, 배율, 원본 기준점(x,y), 게임 기준점(x,y))]"""
    B=[box(q) for q,*_ in L];im=[];pos=[]
    for (q,s,o,g),b in zip(L,B):
        w,h=round((b[2]-b[0])*s*D),round((b[3]-b[1])*s*D)
        im.append(cv2.resize(q[b[1]:b[3],b[0]:b[2]],(w,h),interpolation=cv2.INTER_AREA)*tn);im[-1][...,:3]=np.minimum(im[-1][...,:3],im[-1][...,3:]);pos.append((g[0]+(b[0]-o[0])*s,g[1]+(b[1]-o[1])*s))
    W,H=max(i.shape[1] for i in im)+2,max(i.shape[0] for i in im)+2;C=[]
    for i in im:c=np.zeros((H,W,4),np.float32);c[1:1+i.shape[0],1:1+i.shape[1]]=i;C.append(c)
    save(C,p)
    return dict(frame_width=W,frame_height=H,frames=len(C),offset_x=-1,offset_y=-1),dict(scale=1/D,foot=0,ground=0,body=[round(float(x),2) for x,_ in pos],drop=[round(float(y),2) for _,y in pos])
def fx(L,s,D,at,p,skew=0.):
    """at=(원본 x,y 점이 놓일 게임 자리). skew: 오른쪽으로 갈수록 내려가는 거리(게임 px / 원본 폭)"""
    (ox,oy),(gx,gy)=at;B=[b for b in map(box,L) if b];b=[min(v[0] for v in B),min(v[1] for v in B),max(v[2] for v in B),max(v[3] for v in B)]
    w,h=round((b[2]-b[0])*s*D),round((b[3]-b[1])*s*D);ex=int(abs(skew)*D)+1;C=[]
    for q in L:
        c=cv2.resize(q[b[1]:b[3],b[0]:b[2]],(w,h),interpolation=cv2.INTER_AREA);c=cv2.copyMakeBorder(c,1,ex,1,1,cv2.BORDER_CONSTANT)
        if skew:c=cv2.warpAffine(c,np.float32([[1,0,0],[skew*D/(1280*s*D),1,(b[0]*s-ox*s)*skew/(1280*s)]]),(c.shape[1],c.shape[0]),flags=cv2.INTER_LINEAR)
        y=gy+(b[1]-oy)*s+(np.arange(c.shape[0])-1)/D;c=c*np.clip((86-y)/16,0,1).astype(np.float32)[:,None,None]   # 연출 층 아래 끝(87)에서 반듯하게 잘리지 않게
        C.append(c)
    save(C,p);H,W=C[0].shape[:2]
    m=[round(gx+(b[0]-ox)*s-1/D,2),round(gy+(b[1]-oy)*s-1/D,2),round(1/D,4),round(1/D,4)]
    return dict(frame_width=W,frame_height=H,frames=len(C),offset_x=0,offset_y=0),[m]*len(C)
def rim(L,X0,Y0,D):
    """전투 창 위(-121)와 양옆(-166, 494)을 벗어나는 낱잎·바람이 반듯하게 잘리지 않고 끝에서 스러지게 한다."""
    h,w=L[0].shape[:2];y=Y0+np.arange(h)/D;x=X0+np.arange(w)/D;m=(np.clip((y+119)/11,0,1)[:,None]*(np.clip((x+164)/10,0,1)*np.clip((492-x)/14,0,1))[None])[...,None].astype(np.float32);return [q*m for q in L]
def fade(L,a,b):return [q*float(np.clip(1-(k-a)/(b-a),0,1)) for k,q in enumerate(L)]
def edge(q,w,right=True):
    m=np.ones(1280,np.float32);r=np.linspace(0,1,w)**1.0;m[:w]=r
    if right:m[-w:]=r[::-1]
    return q*m[None,:,None]
def clean(q):                           # 꽃잎 사이의 옅은 안개와 흰 줄을 지우고 위아래 끝을 부드럽게
    from scipy import ndimage as nd
    q=q[:];a=np.clip((q[...,3]-.4)/.5,0,1);q=q*(a/np.maximum(q[...,3],.01))[...,None]
    l,n=nd.label(a>.1)
    if n:
        i=np.arange(1,n+1);c=q[...,:3];s=nd.mean(c.max(2)-c.min(2),l,i)/np.maximum(nd.mean(c.max(2),l,i),.01);q=q*(~np.isin(l,i[(s<.16)|(nd.sum(a>.1,l,i)<25)]))[...,None]
    m=np.ones(720,np.float32);m[:50]=np.linspace(0,1,50);m[-50:]=m[:50][::-1];return Q((q*m[:,None,None]*255+.5).clip(0,255).astype(np.uint8))
def leaf_cut():
    v,e=Clip('deer.mp4',True),Clip('petal.mp4',False);s=SZ['leafkid']['target']/269;FPS=20
    a=seq((0,18,1.5),(18,38,3.3),(38,62,1.0),(62,97,2.0));rel=next(k for k,n in enumerate(a) if n>=43)
    b=seq((0,28,2.4),(28,48,4.5),(48,62,1.8),(62,96,1.7));hit=next(k for k,n in enumerate(b) if n>=62)
    n=max(len(a),rel+len(b));a+=[96]*(n-len(a))
    c,f=body([(v[k],s,(460,604),(0,G)) for k in a],1.6,OUT+'leafkid/leaf_cut.webp',tone('leafkid',v[0]))
    k=.285;mx,my=(826-460)*s-4,G+(262-604)*s                    # 입 앞에서 시작해 상대 가슴에서 터진다
    g,m=fx(fade([clean(e[i]) for i in b],len(b)-9,len(b)),k,1.4,((0,372),(mx,my)),OUT+'leafkid/leaf_cut_vfx.webp',skew=(8-(my-(372-345)*k))*1280/935)
    return 'leafkid','leaf_cut',c,f,g,m,rel,hit,n/FPS,dict(field_flash=.12,shake=4.0,shake_time=.22)
def thorn_lance():
    import wavefx as wf
    v=Clip('thorn.mp4',True);s=SZ['thornknight']['target']/294;FPS=20;D=1.4
    a=seq((0,16,1.6),(16,31,2.1),(31,41,1.0),(41,70,1.15),(70,97,1.35));rel=next(k for k,n in enumerate(a) if n>=35)
    L,hit=wf.make(D);n=max(len(a),rel+len(L));a+=[96]*(n-len(a))
    a=[{34:33,35:38,36:38,37:38}.get(k,k) for k in a]                 # 먼지가 번진 두 칸은 바로 다음 자세로
    sm=lambda z,r:np.convolve(np.pad(z,r,'edge'),np.ones(2*r+1)/(2*r+1),'valid')
    z=294/sm(np.array([(v[k][...,3]>.4).sum()**.5 for k in a]),4)      # 원본에서 몸이 조금씩 커지는 것을 되돌려 늘 같은 크기로
    def lean(k,d):                                             # 앞발을 들 때 뒷발굽을 축으로 몸을 앞으로 기울인다 (크기는 그대로)
        return cv2.warpAffine(v[k][:],cv2.getRotationMatrix2D((335,640),-float(d),1),(1280,760),flags=cv2.INTER_LINEAR)
    need=[]
    for k,q in zip(a,z):
        d=0
        while d<30 and k<34 and (640-box(lean(k,d),.4,0)[1])*s*q>188:d+=2
        need.append(d)
    need=np.array(need,float);need=np.array([np.pad(need,2,'edge')[k:k+5].max() for k in range(n)]);need=sm(need,2);need[np.array(a)>=34]=0;print('기울임',need.max(),'크기 보정',z.min().round(3),z.max().round(3))
    im=[(lean(k,d) if d>.2 else v[k][:]) for k,d in zip(a,need)]
    c,f=body([(m,s*q,(480,636),(0,G-.22*d)) for m,q,d in zip(im,z,need)],1.3,OUT+'thornknight/thorn_lance.webp',tone('thornknight',v[0]))
    L=rim(L,wf.BX,wf.BY,D)
    B=[t for t in map(box,L) if t];x0,y0,x1,y1=min(t[0] for t in B),min(t[1] for t in B),max(t[2] for t in B),max(t[3] for t in B)
    L=[q[y0:y1,x0:x1] for q in L];save(L,OUT+'thornknight/thorn_lance_vfx.webp')
    g=dict(frame_width=x1-x0,frame_height=y1-y0,frames=len(L),offset_x=0,offset_y=0);m=[[round(wf.BX+x0/D,2),round(wf.BY+y0/D,2),round(1/D,4),round(1/D,4)]]*len(L)
    return 'thornknight','thorn_lance',c,f,g,m,rel,hit,n/FPS,dict(field_flash=.2,shake=10.0,shake_time=.4)
def gale_glide():
    v,r,e=Clip('g1.mp4',True),Clip('g2.mp4',True),Clip('wind.mp4',False);s=SZ['galemouse']['target']/184;FPS=22
    t=cv2.resize(v[96][200:460,780:1190],(205,130));cut=lambda n,cx:cv2.resize(v[n][200:460,max(int(cx)-196,0):max(int(cx)-196,0)+410],(205,130))
    def cx(n):q=v[n][...,3]>.4;return float((q*np.arange(1280)).sum()/q.sum())
    sc={n:float(np.abs(cut(n,cx(n))-t).mean()) for n in range(52,86)};lp=min(sc,key=sc.get);print('되풀이 칸',lp,round(sc[lp],4),'중앙값',round(float(np.median(list(sc.values()))),4),flush=True)
    a1=seq((0,16,2.0),(16,36,5.0),(36,96,2.4));L=[(v[n],s,(218,534),(0,G)) for n in a1]
    x=(976-218)*s;sp=11.;d=x;n=lp;c0=cx(lp)
    while d<250+REACH-60:                                       # 상대를 지나 창 밖으로 (날갯짓을 이어서)
        n+=2.4;sp=min(sp*1.12,24);d+=sp;k=int(round(n));k=k if k<=96 else lp+(k-96)
        if n>96:n=lp+(n-96)
        q=v[k];L.append((q,s,(cx(k),534),(d,G)))
    out=len(L)
    G2=lambda n:s*(1+(1/1.42-1)*min(n/30,1))
    x0=(181-511)*G2(0);y0=G-(642-331+80)*G2(0)                  # 복귀 첫 칸에서의 몸 가운데
    N=11;P=[]
    for k in range(N):                                          # 왼쪽 밖에서 날아 들어온다. 끝 칸 자세 = 복귀 영상 첫 자세
        f=96-(N-k)*2.4;P.append((v[int(round(f))],s,(cx(int(round(f))),331),(x0-(N-k)*13.0,G+24-(642-251)*s+(N-k)*.6)))
    L+=P
    b2=seq((0,58,2.2));L+=[(r[n],G2(n),(511,642),(0,G+24*(1-min(n/30,1)))) for n in b2]
    L+=[(v[n],s,(218,534),(0,G)) for n in seq((13,-1,2.6))]
    c,f=body(L,1.6,OUT+'galemouse/gale_glide.webp',tone('galemouse',v[0]))
    b=seq((2,18,2.2),(18,34,4.0),(34,50,2.0),(50,78,2.3));hit=next(k for k,n in enumerate(b) if n>=14)
    near=next(k for k,n in enumerate(a1) if n>=93);rel=near-hit
    g,m=fx(fade([edge(e[i],60) for i in b],len(b)-7,len(b)),.235,1.4,((640,380),(REACH,2)),OUT+'galemouse/gale_glide_vfx.webp')
    print('나감',out,'복귀',out+N,'전체',len(L))
    return 'galemouse','gale_glide',c,f,g,m,rel,hit,len(L)/FPS,dict(field_flash=.3,shake=9.0,shake_time=.32)
def leaf_storm():                       # 숲사슴 꽃잎 날리기: 뿔을 두 번 휘둘러 꽃보라 두 줄기 → 상대를 감싸 돌다 터진다
    import petalfx as pf
    v=Clip('deer2.mp4',True);s=SZ['leafwarrior']['target']/258;FPS=20
    a=seq((0,12,2.4),(12,16,1.3),(16,31,4.0))+[31,32,34,35,36,38,40,42,43,44,45,46,48,50,52,54,56]+[58,60,63,65,67,70,72,74,76,79]+seq((80,97,1.0));rel=a.index(43)
    im={}
    for k in {*a,*range(11),96}:
        q=v[k][:]
        if k==42:q[:58]=0                                       # 뿔 위의 빠른 줄 잔상
        im[k]=q
    def lean(k,d):return cv2.warpAffine(im[k],cv2.getRotationMatrix2D((300,630),-float(d),1),(1280,760),flags=cv2.INTER_LINEAR) if d>.2 else im[k]
    need=[]
    for k in a:                                                 # 창 위로 넘칠 때만 뒷발굽을 축으로 앞으로 기울인다
        d=0
        while d<34 and 30<k<43 and (630-box(lean(k,d),.4,0)[1])*s>173:d+=2
        need.append(d)
    need=np.array(need,float);need=np.maximum(need,np.convolve(np.pad(need,2,'edge'),[.1,.25,.3,.25,.1],'valid'));print('기울임',need.max())
    second=a.index(67)
    L,hit=pf.make(SRC+'petal_sprites.webp',1.4,FPS,lambda w:((128,-34),(112,-14))[w],X=REACH,waves=((0.,.32,84),((second-rel)/FPS,.24,46)),burst=(second-rel)/FPS+.75,end=(second-rel)/FPS+1.95)
    n=max(len(a),rel+len(L));a+=([96]+seq((0,10,1.0),(10,0,1.0))+[96]*99)[:n-len(a)];need=np.append(need,np.zeros(n-len(need)))
    c,f=body([(lean(k,d),s,(470,630),(0,G)) for k,d in zip(a,need)],1.36,OUT+'leafwarrior/leaf_cut.webp',tone('leafwarrior',v[0]))
    L=rim(L,pf.X0,pf.Y0,1.4)
    B=[t for t in map(box,L) if t];x0,y0,x1,y1=min(t[0] for t in B),min(t[1] for t in B),max(t[2] for t in B),max(t[3] for t in B)
    save([q[y0:y1,x0:x1] for q in L],OUT+'leafwarrior/leaf_cut_vfx.webp')
    g=dict(frame_width=x1-x0,frame_height=y1-y0,frames=len(L),offset_x=0,offset_y=0);m=[[round(pf.X0+x0/1.4,2),round(pf.Y0+y0/1.4,2),round(1/1.4,4),round(1/1.4,4)]]*len(L)
    return 'leafwarrior','leaf_cut',c,f,g,m,rel,hit,n/FPS,dict(field_flash=.24,shake=8.0,shake_time=.34)
def gale_storm():                       # 천공수호람 칼바람 활공: 망토를 펴고 베고 지나가면 벤 자리에 회오리가 서서 터진다
    v,r,e=Clip('ty1.mp4',True,True),Clip('ty2.mp4',True,True),Clip('storm.mp4',False,True);s=SZ['typhoonmouse']['target']/220;FPS=22
    def cxy(c,n):q=c[n][...,3]>.4;return float((q.sum(0)*np.arange(1280)).sum()/q.sum()),float((q.sum(1)*np.arange(720)).sum()/q.sum())
    def cut(n):x,y=cxy(v,n);M=np.float32([[.5,0,128-x*.5],[0,.5,72-y*.5]]);return cv2.warpAffine(v[n][:],M,(256,144))
    t=cut(86);sc={n:float(np.abs(cut(n)-t).mean()) for n in range(58,77)};lp=min(sc,key=sc.get);print('되풀이 칸',lp,round(sc[lp],4),'중앙값',round(float(np.median(list(sc.values()))),4),flush=True)
    a1=seq((0,12,2.0),(12,40,5.6),(40,58,1.5),(58,86,2.5))+[86];L=[(v[n],s,(230,519),(0,G)) for n in a1];X=[(cxy(v,n)[0]-230)*s for n in a1]
    c0=cxy(v,86);d=X[-1];yb=G+(c0[1]-519)*s;sp=max(X[-1]-X[-3],14)/2;n=lp
    while d<REACH+300:
        sp=min(max(sp,9)*1.16,30);d+=sp;n+=2.2;n=lp+(n-86) if n>86 else n;k=int(round(n));c=cxy(v,k);L.append((v[k],s,c,(d,yb)));X.append(d)
    out=len(L);near=next(k for k,x in enumerate(X) if x>=REACH-40)
    c0=cxy(r,0);x0,y0=(c0[0]-230)*s,G+(c0[1]-520)*s;N=11
    for k in range(N):f=int(round(86-(N-k)*2.4));w=N-k;L.append((v[f],s,cxy(v,f),(x0-w*22.,y0-w*1.6)))
    foot=lambda n:520+16*float(np.clip((n-24)/16,0,1));side=lambda n:230+11*float(np.clip((n-60)/25,0,1))
    L+=[(r[n],s,(side(n),foot(n)),(0,G)) for n in seq((0,20,2.4),(20,46,2.0),(46,66,5.0),(66,97,2.5))]
    c,f=body(L,1.35,OUT+'typhoonmouse/gale_glide.webp',tone('typhoonmouse',v[0]))
    b=seq((2,9,1.2),(9,24,5.0),(24,42,2.0),(42,72,2.1))+[74,75]+seq((77,96,1.5));hit=next(k for k,n in enumerate(b) if n>=5);rel=near-hit
    yy,xx=np.mgrid[:720,:1280].astype(np.float32);R=np.hypot((xx-655)/640,(yy-370)/365);M=np.clip((1-R)/.3,0,1)[...,None]
    top=np.clip((np.arange(720)-4)/46,0,1).astype(np.float32)[:,None,None];ang=np.degrees(np.arctan2(yy-330,xx-660))
    sweep=lambda q,u:q*np.clip((u-((280-ang)%360)/360)/.09+.5,0,1).astype(np.float32)[...,None]      # 원본 첫 칸들은 칼날이 위 끝에서 잘려 있어, 온전한 칸을 왼쪽 위부터 그어 낸다
    whole=lambda i:e[i][:] if i>4 else sweep(e[6][:],(.27,.47,.66)[min([n for n in b if n<=4].index(i),2)])
    burst=lambda i:edge((e[i]*M if i>=74 else whole(i))*top,70)            # 터지는 바람이 화면 끝에서 네모나게 끊기지 않게
    g,m=fx(fade([burst(i) for i in b],len(b)-6,len(b)),.274,1.4,((655,635),(REACH,G+2)),OUT+'typhoonmouse/gale_glide_vfx.webp')
    print('나감',out,'복귀',out+N,'전체',len(L),'효과 끝',rel+len(b))
    return 'typhoonmouse','gale_glide',c,f,g,m,rel,hit,len(L)/FPS,dict(field_flash=.34,shake=11.0,shake_time=.4)
class Third:                            # 세 정령을 나란히 찍은 영상에서 한 마리만 (칸 -1 = 대기 그림)
    def __init__(s,p,still,a,b):
        s.f=[f[:,a:b] for f in read(p)];s.still=cv2.cvtColor(cv2.imread(SRC+still),cv2.COLOR_BGR2RGB)[:,a:b];s.c={};s.bg=np.median(s.f[0][:12].reshape(-1,3),0).astype(np.float32)/255
    def __getitem__(s,n):
        if n not in s.c:
            f=s.still if n<0 else s.f[min(n,len(s.f)-1)];g=np.float32([1,0,1]) if n<0 else s.bg;s.c[n]=shade(key(f,True,bg=g),f,g)
        return s.c[n].copy()
def lift(q,g):                          # 영상에서 탁해진 털빛을 대기 그림만큼 밝힌다(먹선은 그대로)
    a=q[...,3:];c=np.where(a>.02,q[...,:3]/np.maximum(a,.02),0).clip(0,1);y=c.max(2,keepdims=True);w=np.clip((y-.12)/.33,0,1);return np.dstack([c**(1-(1-g)*w)*a,a]).astype(np.float32)
def rootsq(q):return float((q[...,3]>.4).sum())**.5
def deer(i,k,x,a,L,hit,rel,FPS,D,pr,lim,src='deer3',gy=610,lf=1.):
    """x=(왼쪽, 오른쪽, 발 가운데) 원본 좌표. a=칸 차례. 창 위로 넘치면 뒷발굽을 축으로 기울이거나(lean) 덜 뛰게(drop) 한다."""
    import plantfx as pf
    v=Third(src+'.mp4',src+'_start.png',x[0],x[1]);s=SZ[i]['target']/rootsq(v[-1]);cx=x[2]-x[0];n=max(len(a),rel+len(L));a=a+[-1]*(n-len(a));I=[];need=[]
    piv=(cx-(x[2]-x[0])*.52,gy)
    for m in a:
        q=v[m];d=0.
        if lf<1 and m>=0:q=lift(q,lf)
        if lim[0]=='lean':
            r=q
            while d<30 and (gy+2-box(r,.4,0)[1])*s>lim[1]:d+=2;r=cv2.warpAffine(q,cv2.getRotationMatrix2D(piv,-d,1),(q.shape[1]+60,760),flags=cv2.INTER_LINEAR)
        else:d=max((gy-box(q,.4,0)[1])*s-lim[1],0)
        I.append(q);need.append(d)
    need=np.array(need,float);need=np.maximum(need,np.convolve(np.pad(need,2,'edge'),[.1,.25,.3,.25,.1],'valid'));print(i,'넘침 보정',lim[0],need.max().round(1))
    if lim[0]=='lean':I=[cv2.warpAffine(q,cv2.getRotationMatrix2D(piv,-float(d),1),(q.shape[1]+60,760),flags=cv2.INTER_LINEAR) if d>.2 else q for q,d in zip(I,need)];need=need*0
    c,f=body([(q,s,(cx,gy-2),(0,G+d)) for q,d in zip(I,need)],D,OUT+f'{i}/{k}.webp',tone(i,v[-1]))
    L=rim(L,pf.X0,pf.Y0,1.4)
    B=[t for t in map(box,L) if t];x0,y0,x1,y1=min(t[0] for t in B),min(t[1] for t in B),max(t[2] for t in B),max(t[3] for t in B);E=1.4
    save([q[y0:y1,x0:x1] for q in L],OUT+f'{i}/{k}_vfx.webp')
    g=dict(frame_width=x1-x0,frame_height=y1-y0,frames=len(L),offset_x=0,offset_y=0);m=[[round(pf.X0+x0/E,2),round(pf.Y0+y0/E,2),round(1/E,4),round(1/E,4)]]*len(L)
    return i,k,c,f,g,m,rel,hit,n/FPS,pr
def leaf_whirl():                       # 꽃사슴 잎새 폭풍: 폴짝 돌면 잎 회오리가 일어 상대에게 옮겨 간다
    import plantfx as pf
    a=[-1]+seq((0,12,.75),(12,36,1.15),(36,72,2.2))+[-1];rel=a.index(13);L,hit=pf.whirl(SRC+'plant_sprites.webp',1.4,20)
    return deer('leafkid','leaf_storm',(0,425,205),a,L,hit,rel,20,1.9,dict(field_flash=.16,shake=6.0,shake_time=.26),('drop',168))
def vine_stab():                        # 숲사슴 덩굴 찌르기: 뿔을 땅에 박으면 덩굴이 땅을 뚫고 가 상대를 감아 조인다
    import plantfx as pf
    a=[-1]+seq((0,20,2.6),(20,28,1.3),(28,50,1.5),(50,72,1.7))+seq((10,-1,2.0))+[-1];rel=next(k for k,n in enumerate(a) if n>=25);L,hit=pf.vines(SRC+'plant_sprites.webp',1.4,20,start=112)
    return deer('leafwarrior','leaf_shield',(425,845,625),a,L,hit,rel,20,1.7,dict(field_flash=.2,shake=8.0,shake_time=.32),('lean',178))
def thorn_stab():                       # 신록사슴 덩굴 찌르기: 앞발을 내리찍고 뿔을 박으면 가시 고목 덩굴이 덮친다
    import plantfx as pf
    a=[-1]+seq((0,24,2.4),(24,36,1.3),(36,66,1.7),(66,80,1.7))+seq((8,-1,2.0))+[-1];rel=next(k for k,n in enumerate(a) if n>=30);L,hit=pf.vines(SRC+'plant_sprites.webp',1.4,20,thorn=True,start=128)
    return deer('thornknight','leaf_shield',(845,1280,1028),a,L,hit,rel,20,1.5,dict(field_flash=.28,shake=11.0,shake_time=.42),('lean',186))
def tail_whirl():                       # 꼬마날다람 꼬리 회오리: 꼬리를 풍차처럼 돌려 일으킨 작은 회오리가 상대를 휘감는다
    import windfx as wf
    a=[-1]+seq((1,20,2.4),(20,44,1.25),(44,60,1.8),(60,96,2.6))+[-1];rel=next(k for k,n in enumerate(a) if n>=24);L,hit=wf.tail_twister(SRC+'wind_sprites.webp',1.4,20)
    return deer('whirlmouse','tail_cyclone',(0,415,200),a,L,hit,rel,20,2.0,dict(field_flash=.16,shake=6.0,shake_time=.26),('drop',170),'mouse3',615,.76)
def twin_blades():                      # 질풍날다람 바람칼날 옛 버전(몸 영상 + 코드 칼날): 두 번 베어 낸 두꺼운 칼날 두 장이 엇갈려 X자로 꽂힌다
    import windfx as wf
    a=[-1]+seq((1,20,2.2),(20,30,1.3),(30,50,1.7))+[50]+seq((57,74,2.0),(74,96,2.2))+[-1];rel=next(k for k,n in enumerate(a) if n>=24);g=(a.index(50)-rel)/20;L,hit=wf.air_blades(SRC+'wind_sprites.webp',1.4,20,g)
    return deer('galemouse','air_blade',(432,848,610),a,L,hit,rel,20,2.0,dict(field_flash=.2,shake=8.0,shake_time=.3),('lean',173),'mouse3',615,.76)
def gale_whole():                       # 질풍날다람 바람칼날(적용본): 몸과 스킬을 한 영상에 함께 찍음
    import whole;return whole.gale()
def king_storm():                       # 천공수호람 천공의 대폭풍: 두 손을 모았다 내밀면 창을 가득 채우는 회오리가 솟는다
    import windfx as wf
    a=[-1]+seq((1,16,2.2),(16,50,3.6),(50,58,1.0),(58,76,.85),(76,96,2.0))+[-1];rel=next(k for k,n in enumerate(a) if n>=54);L,hit=wf.sky_storm(SRC+'wind_sprites.webp',1.4,20)
    return deer('typhoonmouse','typhoon_tail',(864,1280,1035),a,L,hit,rel,20,1.8,dict(field_flash=.32,shake=12.0,shake_time=.5),('lean',173),'mouse3',615,.76)
def run(k):
    return globals()[k]()
if __name__=='__main__':
    for i in('leafkid','thornknight','galemouse','leafwarrior','typhoonmouse','whirlmouse'):os.makedirs(OUT+i,exist_ok=True)
    K=sys.argv[3:] or ['leaf_cut','thorn_lance','gale_glide','leaf_storm','gale_storm','leaf_whirl','vine_stab','thorn_stab','tail_whirl','gale_whole','king_storm']
    P=json.load(open(REPO+'data/spirit_previews.json'));Z=json.load(open(REPO+'data/spirit_sizes.json'))
    for f in('spirit_previews.json','spirit_sizes.json'):
        if os.path.exists(OUT+f):
            if f[7]=='p':P=json.load(open(OUT+f))
            else:Z=json.load(open(OUT+f))
    with ProcessPoolExecutor(2) as x:
        for i,k,c,f,g,m,rel,hit,sec,pr in x.map(run,K):
            n=c['frames'];c.update(seconds=round(sec,2),release=round(rel/n,4),impact=round((rel+hit)/n,4),sync_hit=True,sized=True,effect=dict(g,start_frame=rel,impact_frame=hit,keep_on_miss=True),presentation=pr)
            P[i]['casts'][k]=c;Z[i].setdefault('casts',{})[k]=dict(f,fx=m);print(k,n,'칸',sec,'초 발사',rel,'명중',rel+hit)
    I=lambda o:o.item()
    open(OUT+'spirit_previews.json','w').write(json.dumps(P,ensure_ascii=False,default=I,indent='\t')+'\n');json.dump(Z,open(OUT+'spirit_sizes.json','w'),ensure_ascii=False,default=I,separators=(',',':'))
