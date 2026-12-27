"""꽃잎 낱장(petal_sprites.webp)을 하나하나 날려 만드는 꽃보라: 두 갈래로 꼬여 날아가 → 상대를 감싸 돌고 → 조였다가 → 터져 흩날린다."""
import cv2,numpy as np
X0,Y0,X1,Y1=-20,-126,520,88                # 그림이 담는 게임 좌표 범위
def atlas(p):
    a=cv2.cvtColor(cv2.imread(p,cv2.IMREAD_UNCHANGED),cv2.COLOR_BGRA2RGBA).astype(np.float32)/255;a[...,:3]*=a[...,3:]
    S=[a[i//6*72:i//6*72+72,i%6*72:i%6*72+72] for i in range(24)];return S[:16],S[16:20],S[20:22]   # 꽃잎, 꽃송이, 잎
sm=lambda x,a,b:(lambda u:u*u*(3-2*u))(np.clip((x-a)/(b-a),0,1))
def put(c,s,x,y,size,rot,flip,D,al=1.,dim=0.,x0=None):
    """flip: 뒤집히는 각도(폭이 cos로 좁아졌다 넓어진다)"""
    k=size*D/64;f=np.cos(flip);f=np.sign(f or 1)*max(abs(f),.16);cr,sr=np.cos(rot),np.sin(rot)
    M=k*np.float32([[cr*f,-sr],[sr*f,cr]]);r=int(size*D*.62)+3;cx,cy=(x-(X0 if x0 is None else x0))*D,(y-Y0)*D;ix,iy=int(cx),int(cy)
    if ix<-r or iy<-r or ix>c.shape[1]+r or iy>c.shape[0]+r:return
    if k<1:s=cv2.GaussianBlur(s,(0,0),max(.5/k-.5,.01))           # 줄일 때 거칠어지지 않게
    t=np.float32([r+cx-ix,r+cy-iy])-M@np.float32([36,36]);q=cv2.warpAffine(s,np.hstack([M,t[:,None]]),(2*r,2*r),flags=cv2.INTER_LINEAR)
    if f<0:q=q*np.float32([1.0,.93,.95,1])                      # 뒷면은 조금 짙게
    if dim:q=q*np.float32([1-dim*.5,1-dim*.7,1-dim*.55,1])
    x0,y0=max(ix-r,0),max(iy-r,0);x1,y1=min(ix+r,c.shape[1]),min(iy+r,c.shape[0])
    if x1<=x0 or y1<=y0:return
    q=q[y0-iy+r:y1-iy+r,x0-ix+r:x1-ix+r]*al;b=c[y0:y1,x0:x1];b[:]=q+b*(1-q[...,3:])
def make(p,D,fps,src,X=328.,waves=((0.,.32,84),(.62,.24,46)),burst=1.35,end=2.5,seed=5):
    """src(파도 번호)=꽃잎이 떠나는 자리. 돌려주는 값: 칸들, 터지는 칸"""
    PT,FL,LF=atlas(p);R=np.random.default_rng(seed);P=[]
    for w,(t0,du,n) in enumerate(waves):
        for k in range(n):
            u=R.random();kind=1 if u<.15 else(2 if u>.96 else 0);z=R.uniform(.75,1.3)
            P.append(dict(te=t0+du*k/n,T=R.uniform(.40,.52),w=w,st=k%2,s=(PT,FL,LF)[kind][R.integers(16 if kind==0 else(4 if kind==1 else 2))],
             size={0:15,1:21,2:14}[kind]*z,rot=R.uniform(0,6.3),vr=R.uniform(-7,7),fl=R.uniform(0,6.3),vf=R.uniform(5,12)*(.25 if kind==1 else 1),
             j=R.normal(0,1,2),h=R.uniform(-92,50),rise=R.uniform(-55,-15),th=R.uniform(0,6.3),om=R.uniform(9.5,13.5),rr=R.uniform(.82,1.2),
             a=R.uniform(0,6.283),d=R.uniform(45,185),hang=R.uniform(.45,.95),ph=R.uniform(0,6.3)))
    B=[dict(s=FL[k%4],a=k/15*6.283+R.uniform(-.15,.15),d=R.uniform(80,165),size=R.uniform(25,37),rot=R.uniform(0,6),vr=R.uniform(-4,4),hang=R.uniform(.4,.8),ph=R.uniform(0,6),fl=R.uniform(-.4,.4)) for k in range(15)]
    B+=[dict(s=PT[R.integers(16)],a=R.uniform(0,6.283),d=R.uniform(40,190),size=R.uniform(14,23),rot=R.uniform(0,6),vr=R.uniform(-8,8),hang=R.uniform(.4,.95),ph=R.uniform(0,6),fl=9) for k in range(44)]
    cy=-14.
    def swirl(q,t):                       # 상대 둘레를 도는 자리
        g=sm(t,burst-.22,burst-.02);h=q['h']+q['rise']*(t-.8);h=-98+(h+98)%150;f=np.clip((52-h)/150,0,1)
        r=(30+36*f)*q['rr']*(1-.45*g);h=h+(cy-h)*.42*g;r*=1-g*(1-np.sqrt(max(1-((h-cy)/52)**2,.12)));a=q['th']+q['om']*t+4*g*(t-burst+.22)*8;sway=7*np.sin(t*7+h*.03)*(1-g)
        return X+sway+r*np.cos(a),h+r*.30*np.sin(a),np.sin(a)
    def at(q,t):
        u=(t-q['te'])/q['T'];sx,sy=src(q['w']);v=np.clip(u,0,1)
        ang=2*np.pi*1.15*v+np.pi*q['st']+.35*q['j'][0]+q['w'];A=(8+30*np.sin(np.pi*min(v*.9+.08,1)))*(1+.22*q['j'][1])
        x=sx+(X-20-sx)*(v**.92)+q['j'][0]*9*min(v*3,1);y=sy+(-8-sy)*v+A*np.sin(ang)+q['j'][1]*6;z=np.cos(ang)
        m=sm(u,.78,1.25)
        if m>0:a,b,c=swirl(q,t);x,y,z=x+(a-x)*m,y+(b-y)*m,z+(c-z)*m
        return x,y,z
    out=[];N=int(round(end*fps));hit=int(np.ceil(burst*fps-1e-6))
    for k in range(N):
        t=k/fps;c=np.zeros((int((Y1-Y0)*D),int((X1-X0)*D),4),np.float32);L=[]
        for q in P:
            if t<q['te']-1e-6 or(q['te']+q['T']*.9>burst and t>burst+.2):continue
            if t<burst:
                x,y,z=at(q,t);sz=q['size']*(1+.24*z)*(.55+.45*min((t-q['te'])/.1,1));L.append((z,q['s'],x,y,sz,q['rot']+q['vr']*t,q['fl']+q['vf']*t,1.,max(-z,0)*.16))
            else:
                x,y,z=at(q,burst);w=t-burst;e=1-np.exp(-5.2*w);d=q['d']*e
                x+=np.cos(q['a'])*d+9*np.sin(w*6+q['ph'])*min(w*3,1);y+=np.sin(q['a'])*d*.66+(46*w*w+16*w)*min(w*2,1)
                al=1-sm(w,q['hang'],q['hang']+.2);L.append((z,q['s'],x,y,q['size']*(1+.16*z)*(.6+.4*al),q['rot']+q['vr']*t,q['fl']+q['vf']*(burst+w*.75),al,0))
        if t>=burst:
            w=t-burst+.5/fps;e=1-np.exp(-6.5*w)
            for q in B:
                al=1-sm(w,q['hang'],q['hang']+.22);x=X+np.cos(q['a'])*q['d']*e+7*np.sin(w*5+q['ph'])*min(w*3,1);y=cy+np.sin(q['a'])*q['d']*.62*e+(44*w*w+14*w)*min(w*2,1)
                L.append((2,q['s'],x,y,q['size']*(.45+.55*min(w/.12,1))*(.65+.35*al),q['rot']+q['vr']*w*np.exp(-w),(q['fl']*np.sin(w*5+q['ph'])*2 if q['fl']<5 else q['ph']+8*w),al,0))
        for _,s,x,y,sz,ro,fl,al,dm in sorted(L,key=lambda v:v[0]):
            if al>.02:put(c,s,x,y,sz,ro,fl,D,al,dm)
        yy=Y0+np.arange(c.shape[0])/D;c*=np.clip((86-yy)/14,0,1).astype(np.float32)[:,None,None];out.append(c)
    return out,hit
