"""공격 시안 2차: 콩 발사, 제자리 덩굴채찍, 약한 날갯짓 바람, 질풍 가르기 두 안, 회전하는 폭풍 회오리"""
import cv2,numpy as np,subprocess,sys
from PIL import Image,ImageDraw
import av
from av import LY,BD,L,D,trim,comp,W,H,G,PX,FX,cl,sm,ease,Ft,S,burst,ring,bg,foe
P=av.P;leaf=av.leaf;feat=av.feat;N=90
T=['새싹콩 · 새싹 발사','덩굴콩 · 덩굴채찍','삐약호크 · 바람 날갯짓','질풍매 · 질풍 가르기 (가안)','질풍매 · 질풍 가르기 (나안)','폭풍수호매 · 폭풍 강습']
SRC=[0,1,3,4,4,5];HITS=[[31,36,41,46],[39],[40],[33,38,43],[36],[36]]
GR=np.float32([.7,1,.5]);BL=np.float32([.6,.95,1])
wk=np.array(Image.open(S+'walkout/breezebird_big.png').convert('RGBA')).astype(np.float32)/255;wk[...,:3]*=wk[...,3:]
wing=[wk[:,i*336:(i+1)*336] for i in range(8)];UP,MID,DN=wing[5],wing[4],wing[0]
SS=4
def pm(rgb,a):return np.dstack([rgb*a[...,None],a]).astype(np.float32)
def bean():
    """새싹 달린 콩알: 몸과 같은 연두색, 짙은 외곽선"""
    h,w=60,64;K=4;yy,xx=np.mgrid[:h*K,:w*K].astype(np.float32)/K;x=xx-30;y=yy-36+(x/22)**2*4.5
    d=np.hypot(x/22,y/14.5);a=np.clip((1-d)*30,0,1);t=np.clip((y/14.5+x/60+1)/2,0,1)[...,None]
    c=np.float32([.80,.93,.47])*(1-t)+np.float32([.45,.68,.24])*t
    hl=np.exp(-(((x+8)/7)**2+((y+6.5)/2.8)**2));c=c+(1-c)*hl[...,None]*.85
    ln=np.clip((d-.86)/.05,0,1)[...,None];c=c*(1-ln)+np.float32([.17,.29,.10])*ln
    o=pm(c,a);o=cv2.resize(o,(w,h),interpolation=cv2.INTER_AREA)
    return o
BEAN=bean()
def mkleaf():
    h,w=30,54;K=4;yy,xx=np.mgrid[:h*K,:w*K].astype(np.float32)/K;t=np.clip((xx-3)/48,0,1);hw=12*np.clip(np.sin(np.pi*t**.75),0,1)**.9;y=yy-15-3*np.sin(t*3.1)
    d=np.abs(y)/np.maximum(hw,.01);a=np.clip((hw-np.abs(y))*2,0,1)*(xx>3)*(xx<51);c=np.where((y<0)[...,None],np.float32([.72,.90,.42]),np.float32([.50,.76,.28]))
    ln=np.clip((np.abs(y)-hw+2.4)/.8,0,1)[...,None];ln=np.maximum(ln,np.clip(1.1-np.abs(y),0,1)[...,None]*.55);c=c*(1-ln)+np.float32([.17,.31,.10])*ln
    return cv2.resize(pm(c,a),(w,h),interpolation=cv2.INTER_AREA)
LF=mkleaf()
def band(c,pts,w,al,col,line=None):
    """굵기가 변하는 붓질 띠: pts Nx2, w N"""
    o=np.zeros((H*2,W*2),np.float32);q=np.float32(pts)*2
    t=np.gradient(q,axis=0);n=np.stack([-t[:,1],t[:,0]],1)/np.maximum(np.linalg.norm(t,axis=1),.01)[:,None];ww=np.float32(w)[:,None]
    def fill(k):
        o=np.zeros((H*2,W*2),np.uint8);A=q+n*ww*k;B=q-n*ww*k
        for i in range(len(q)-1):cv2.fillConvexPoly(o,np.int32(np.round([A[i],A[i+1],B[i+1],B[i]])),255,cv2.LINE_AA)
        return cv2.resize(o,(W,H),interpolation=cv2.INTER_AREA).astype(np.float32)/255
    if line is not None:
        m=fill(1.0)[...,None]*al;c[:]=c*(1-m)+np.float32(line)*m;m=fill(.62)[...,None]*al
    else:m=fill(1.0)[...,None]*al
    c[:]=c*(1-m)+np.float32(col)*m
def vine(c,hx,hy,f,t0,al=1):
    """손에서 뽑혀 나와 뒤로 젖혔다가 물결치며 앞으로 후려치는 덩굴"""
    u=f-t0;grow=ease(u/9);n=70;s=np.linspace(0,1,n);Lg=495
    if u>32:grow*=1-sm((u-32)/10)
    def base(t):  # 손목 각도: 위로 뽑기 → 뒤로 젖히기 → 앞으로 내려치기
        t=np.asarray(t,np.float32);a=-80-75*np.clip((t-5)/6,0,1)**.8;k=np.clip((t-11)/5.5,0,1);k=k*k*(3-2*k)
        return a+(158+7*np.exp(-np.maximum(t-17,0)*.25))*k
    a=np.deg2rad(base(u-s*4.2)+26*np.sin(s*9-u*.62)*(.45+.55*s)*np.exp(-max(0,u-24)*.03)+(s>.8)*(s-.8)*-900*(1 if u<13 else .55))
    l=Lg*max(grow,.02)/n*(  .50 if u<11 else .50+.56*sm((u-11)/5));x=hx+np.cumsum(np.cos(a))*l;y=np.minimum(hy+np.cumsum(np.sin(a))*l,G+4)
    pts=np.stack([x,y],1);w=(11.5*(1-s)**.8+4.2)*(1-.75*np.clip((s-.93)/.07,0,1))
    band(c,pts,w,al,[.48,.69,.27],[.16,.25,.09])
    band(c,pts-[0,1.6],w*.22,al*.8,[.74,.90,.47])
    if al>.9:
        for k in range(7,n-4,9):
            q=LF;an=np.rad2deg(a[k])+(-55 if (k//9)%2 else 55);D(c,q,x[k],y[k]+(-4 if (k//9)%2 else 4),3,15,s=(.74-.28*s[k])*grow,rot=an)
    return pts
def crescent(c,x,y,R,al,wd=15,tilt=0,col=(.72,.93,1),half=62):
    """앞으로 볼록한 초승달 충격파"""
    t=np.deg2rad(np.linspace(-half,half,40));p=np.stack([x-R+np.cos(t)*R,y+np.sin(t)*R*1.05],1);r=np.deg2rad(tilt);d=p-[x,y];p=np.stack([x+d[:,0]*np.cos(r)-d[:,1]*np.sin(r),y+d[:,0]*np.sin(r)+d[:,1]*np.cos(r)],1)
    w=wd*np.cos(np.linspace(-np.pi/2,np.pi/2,40))**.8+.3
    band(c,p,w,al*.92,col,[.22,.48,.70]);band(c,p+[2,0],w*.25,al,[.97,1,1])
def swirl(c,x,y,R,ph,al,wd=3.2,turns=1.5):
    t=np.linspace(0,1,46);an=ph+t*turns*6.283;r=R*(.15+.85*t);p=np.stack([x+np.cos(an)*r,y+np.sin(an)*r*.8],1);band(c,p,wd*np.sin(np.pi*np.clip(t*.93+.05,0,1))+.3,al,[.80,.95,1],[.36,.62,.78])
def puff(c,k,x,seed,n=7):
    seed=int(seed)
    if not 0<=k<=1:return
    g=np.random.RandomState(seed);o=np.zeros((H,W),np.float32)
    for _ in range(n):
        d=ease(k)*g.uniform(30,115)*g.choice([-1,1]);cv2.ellipse(o,(int(x+d),int(G-4-g.uniform(0,20)*k)),(int(9+20*k),int(6+12*k)),0,0,360,.4*(1-k),-1)
    o=cv2.GaussianBlur(o,(0,0),5)[...,None];c[:]=c*(1-o)+np.float32([.86,.93,.90])*o
def tornado(c,bx,by,ex,ey,R,f,al,front,q):
    """원뿔을 감고 돌며 바깥으로 흘러가는 넓은 바람 띠. front=False면 뒤쪽 절반"""
    ax=np.float32([ex-bx,ey-by]);ln=np.linalg.norm(ax);ax/=max(ln,1);nr=np.float32([-ax[1],ax[0]])
    for k in range(7):
        s0=(k/7+f*.034)%1;ph=k*2.4+f*.68;t=np.linspace(0,np.pi*1.5,40)+ph;fr=np.sin(t)>0;s=np.clip(s0+np.linspace(-.07,.07,40),.01,.96);r=R*(.10+.92*s**1.1)*1.05
        p=np.float32([bx,by])+ax*(s*ln+np.sin(t)*r*.32)[:,None]+nr*(np.cos(t)*r)[:,None];w=(2.5+13*s)*np.sin(np.linspace(.04,np.pi-.04,40))+.2;a=al*float(sm((.93-s0)/.18))*min(1,s0*7)
        idx=np.nonzero(fr==front)[0]
        for g in np.split(idx,np.nonzero(np.diff(idx)>1)[0]+1):
            if len(g)<5:continue
            e=np.clip(np.minimum(np.arange(len(g)),len(g)-1-np.arange(len(g)))/4,.12,1)
            if front:band(c,p[g],w[g]*e,a*.62,[.66,.88,.97],[.30,.54,.74]);band(c,p[g]+ax*w[g][:,None]*.35,w[g]*e*.28,a*.9,[.97,1,1])
            else:band(c,p[g],w[g]*e,a*.5,[.42,.66,.82])
def frame(m,f):
    p=P[SRC[m]];c=bg.copy();hs=HITS[m];h=hs[0];z=p['z'];bird=m>1;col=BL if bird else GR
    weak={0:.5,1:1.15,2:.4,3:.75,4:1.25,5:1.2}[m];a0,a1=8,20;back={0:58,1:60,2:60,3:58,4:62,5:66}[m]
    u=f-a1;dx=dy=rot=0;sx=sy=1;pose='idle';hide=0
    # 피격
    kn=sh=0;last=None
    for q in hs:
        k=f-q
        if k>=0:last=k;kn+=0;
    if last is not None:
        k=last;ext=len(hs)-1 and f<hs[-1]+1;kn=34*weak*(ease(k/4) if k<4 else 1-sm((k-4)/14));sh=np.sin(k*2.4)*7*weak*max(0,1-k/12)
    lift=spin=0
    if m==5 and f>=h:
        k=f-h;e=sm(k/9)*(1-sm((k-20)/9));lift=78*e;spin=360*2*sm(k/27)
        if k>27:kn=0
    fo=foe[:,::-1];fz=175/foe.shape[0]
    # 시전자
    if f<a0:sy=1+.015*np.sin(f*.5)
    elif f<a1:v=sm((f-a0)/(a1-a0));sx,sy=1+.1*v,1-.14*v;dx=-20*v;rot=-7*v
    elif f<back:
        pose='body';v=np.exp(-u*.22)*np.cos(u*.75);sx,sy=1+.14*v,1-.09*v;o=1-sm((f-back+12)/12);dx=12*ease(u/4)*o;rot=3*v
        if m==0:
            for j in range(4):
                r=f-(a1+j*5);  # 쏠 때마다 볼을 부풀렸다가 반동
                if 0<=r<5:dx-=9*np.exp(-r*.7);sx*=1+.06*np.exp(-r*.8)
        if m==1:
            rot=-9*sm(u/9)*(1-sm((u-11)/4))+8*sm((u-11)/4)*(1-sm((u-22)/14));dx=-12*sm(u/9)*(1-sm((u-11)/4))+16*sm((u-11)/4)*o
        if m==3:dy=-30*sm(u/6)*o+6*np.sin(u*.63);dx=20*ease(u/6)*o
        if m==4:dy=-34*sm(u/5)*o
        if m==5:dx=50*ease(u/8)*o;dy=-26*np.sin(np.pi*cl(u/(back-a1)))+3*np.sin(f*1.2)
    else:v=np.exp(-(f-back)*.3)*np.cos((f-back)*.8);sx,sy=1-.07*v,1+.07*v
    X,Y=PX+dx,G+dy-(14 if bird and SRC[m]>3 else 0)
    # 나안: 바람이 되어 꿰뚫고 돌아온다
    if m==4 and u>=0:
        if u<12:X=PX-26*sm(u/9);Y=G-30*sm(u/9)-14
        elif u<18:X=PX-26+(FX+120-PX+26)*((u-12)/6)**1.5;Y=G-44;sx,sy=1.3,.8
        elif u<30:hide=1
        elif f<back:q=ease((u-30)/11);X=-90+(PX+90)*q;Y=G-14-40*(1-q);sx=1+.15*(1-q)
        elif 0:pass
    for x in [] if LY['on'] else ([X] if not hide else [])+[FX]:
        e=np.zeros((H,W),np.float32);cv2.ellipse(e,(int(x),G),(int(72 if x!=FX else 72-lift*.35),13),0,0,360,.35,-1);c*=1-cv2.GaussianBlur(e,(0,0),4)[...,None]
    fi=fo
    if last is not None and last<6:
        w=.75*(1-last/6)*min(1,weak+.05)*(.6 if m==0 else 1);fi=fo.copy();fi[...,:3]=fi[...,:3]*(1-w)+fi[...,3:]*w
    def enemy(al=1):LY['on'] or D(c,fi,FX+kn+sh,G-85-lift,fo.shape[1]/2,fo.shape[0]/2+85/fz-fo.shape[0]/2+(fo.shape[0]/2-85/fz),s=fz,rot=kn*.25+spin+10*np.sin(f*.5)*(lift>5),al=al)
    im=p['body'] if pose=='body' else p['idle'];ax0={0:115,1:165,2:130,3:190,4:190,5:255}[m] if pose=='body' else im.shape[1]/2
    zz=z
    if m==2:
        # 걷기 원화의 날개 자세로 퍼덕인다: 위 → 가운데 → 아래
        im=wing[0] if f<4 else [UP,UP,MID,DN,DN,MID][int(f//2)%6];ax0=168;zz=z*.80
        if f>=back+4:im=wing[0]
        if a0<=f<back:dy=-12-9*np.sin((f%12)/12*6.283);Y=G+dy;sx=sy=1;dx=0;X=PX;rot=-3
        base=318
    else:base=im.shape[0]
    if m==1 and pose=='body':
        im=im.copy();yy,xx=np.mgrid[:im.shape[0],:im.shape[1]];im*=(np.clip((306-xx)/5,0,1))[...,None].astype(np.float32)
    if a0<=f<a1+4 and m!=2:
        v=(f-a0)/(a1+4-a0);o=np.zeros((H,W),np.float32);cv2.ellipse(o,(int(PX),G),(int(105*(1-v*.5)),int(24*(1-v*.5))),0,0,360,1,3,cv2.LINE_AA);c+=cv2.GaussianBlur(o,(0,0),2)[...,None]*col*np.sin(np.pi*cl(v))*.9
    def cast(al=1):
        if not hide:D(BD(c),im,X,Y,ax0,base,s=zz,sx=sx,sy=sy,rot=rot,al=al)
    if m!=5:enemy()
    if m==0:
        cast()
        for j in range(4):
            t0=a1+1+j*5;q=(f-t0)/(hs[j]-t0);x0,y0=PX+18,G-104
            if 0<=q<1:
                x=x0+(FX-22-x0)*q;y=y0+(18 if j%2 else 8)*q-np.sin(np.pi*q)*(34 if j%2 else 20)
                for w in(3,2,1):
                    qq=q-w*.055
                    if qq>0:D(c,BEAN,x0+(FX-22-x0)*qq,y0+(18 if j%2 else 8)*qq-np.sin(np.pi*qq)*(34 if j%2 else 20),30,36,s=.8-.13*w,rot=(f-w)*24+j*70,al=.20/w)
                D(c,BEAN,x,y,30,36,s=.9*min(1,.45+q*4),rot=f*24+j*70)
            r=f-t0
            if 0<=r<5:swirlk=r/5;puffc=np.zeros((H,W),np.float32);cv2.circle(puffc,(int(x0+12),int(y0)),int(7+15*swirlk),1,3,cv2.LINE_AA);c+=cv2.GaussianBlur(puffc,(0,0),1.5)[...,None]*GR*(1-swirlk)*.7
            k=(f-hs[j])/18
            if 0<=k<1:  # 맞은 콩은 튕겨 나가고 새싹이 튼다
                bx,by=FX-25-(70+22*j)*k,G-95+(j%2)*12-70*np.sin(np.pi*min(1,k*1.15))*1+75*k*k
                D(c,BEAN,bx,by,30,36,s=.8,rot=-f*20,al=1-sm((k-.6)/.4));burst(c,k,[LF]+p['parts'][:2],20+j,5,72,.5)
            ring(c,(f-hs[j])/8,GR*.35)
    if m==1:
        cast()
        if u>=0 and f<back+4:
            hx,hy=X+(300-165)*z,Y-(286-157)*z
            for g in(3,2,1):
                if 11<u-g*.6<20:vine(c,hx,hy,f-g*.6,a1,.13)
            tip=vine(c,hx,hy,f,a1)[-1]
            if u<8:burst_k=u/8;puff(c,burst_k,hx,5,4)
        burst(c,(f-h)/22,[LF]+leaf[:3],3,14,150,.7);ring(c,(f-h)/12,GR);puff(c,(f-h)/18,FX,7)
        if 0<=f-h<9:
            q=(f-h)/9;t=np.deg2rad(np.linspace(-150,-150+190*ease(q*1.6+.2),30));band(c,np.stack([FX-10+np.cos(t)*88,G-85+np.sin(t)*62],1),13*np.sin(np.linspace(.05,3.1,30))+.3,1-q,[.86,1,.66],[.40,.66,.25])
    if m==2:
        cast()
        for j in range(4):  # 날개를 내릴 때마다 작은 바람 한 줄기
            t0=a1+j*6;q=(f-t0)/22
            if 0<q<1.12:
                x=PX+70+(FX-25-PX-70)*q;y=G-92+np.sin(q*7+j*1.6)*13+(j%2)*18-8;al=.8*min(1,q*6)*(1-sm((q-.92)/.2))
                rg=p['parts'][0];D(c,rg,x,y,rg.shape[1]/2,rg.shape[0]/2,s=.26+.16*q,sx=1+.12*np.sin(f*1.1+j),rot=np.sin(f*.7+j)*8,al=al);
                t=np.linspace(0,1,24);band(c,np.stack([x-16-58*t,y+7+7*np.sin(t*6+f*.45+j)],1),3.4*np.sin(np.pi*(t*.94+.04)),al*.5,[.82,.96,1],[.42,.66,.80])
                if j%2==0:l=feat[j//2%len(feat)];D(c,l,x-32,y-20+np.sin(f*.4)*7,l.shape[1]/2,l.shape[0]/2,s=.42,rot=f*9,al=al)
        k=(f-h)/20
        if 0<=k<1:rg=p['parts'][0];D(c,rg,FX,G-88,rg.shape[1]/2,rg.shape[0]/2,s=.5+.15*k,rot=k*30,al=.7*(1-sm(k)));burst(c,k,feat,4,4,78,.5)
    if m==3:
        cast()
        for j in range(3):  # 날갯짓 한 번에 충격파 하나, 갈수록 크게
            t0=a1+1+j*5;q=(f-t0)/(hs[j]-t0)
            if 0<q<=1:
                x=X+95+(FX+5-X-95)*q;R=(38+52*ease(q))*(1+.16*j)
                for g in(3,2,1):
                    if q-g*.06>0:crescent(c,X+95+(FX+5-X-95)*(q-g*.06),Y-88+22*q,R*(1-.05*g),.17*(4-g)/2,11)
                crescent(c,x,Y-88+22*q,R,1,15+3*j)
                for g in range(3):yy=Y-88+22*q+(g-1)*R*.62;t=np.linspace(0,1,14);band(c,np.stack([x-30-R*.3-75*t,yy+0*t],1),2.2*(1-t)+.2,.55,[.86,.98,1])
            k=(f-hs[j])/13
            if 0<=k<1:crescent(c,FX+8+42*k,G-92,(90+14*j)*(1+.35*k),(1-k)*.8,15*(1-k)+2,(-16,14,0)[j]);ring(c,k,BL)
        burst(c,(f-hs[2])/24,feat,5,11,165,.9);puff(c,(f-hs[2])/18,FX,3)
    if m==4:
        if 0<=u<12:  # 바람을 두른다
            for j in range(3):swirl(c,X,Y-92,125-u*6-j*14,-f*.6+j*2.1,.65*cl(u/4),4.2,.8)
        if 12<=u<18:
            for g in(3,2,1):D(c,im,X-46*g*((u-11)/6),Y,ax0,base,s=zz,sx=sx,sy=sy,al=.20)
        cast()
        if 12<=u<19:  # 몸 앞의 음속 원뿔
            for g in range(3):crescent(c,X+118-g*48,Y-82,58+g*26,(.95,.6,.35)[g],13-g*3)
        k=(f-h)/16
        if 0<=k<1:  # 지나간 자리에 퍼지는 충격 고리 + 베인 자국
            for g in range(3):
                kk=cl(k*1.25-g*.12)
                if 0<kk<1:
                    t=np.linspace(0,6.283,50);r=(30+95*ease(kk));band(c,np.stack([FX-190+g*105+np.cos(t)*r*.32,G-95+np.sin(t)*r],1),np.full(50,6*(1-kk)+.6),(1-kk),[.86,.98,1],[.30,.56,.76])
            for g,(tl,o) in enumerate(((-28,0),(24,3))):
                kk=cl((f-h-o)/9)
                if 0<kk<1:crescent(c,FX+52,G-88,112,(1-kk),24*(1-kk)+2,tl,(.93,1,1),70)
        burst(c,(f-h)/26,feat,6,14,185,.95);puff(c,(f-h)/18,FX-40,4,11)
        if u>=30 and f<back:
            for g in range(4):t=np.linspace(0,1,14);band(c,np.stack([X-70-110*t,Y-40-g*32+0*t],1),2.4*(1-t)+.2,.5*(1-cl((u-30)/11)),[.86,.98,1])
    if m==5:
        q=ease((u-1)/13) if u>0 else 0;al=(1-sm((f-h-20)/10))*cl(u/3);bx,by=X+62,Y-112;fx=p['fx'];hh,w=fx.shape[:2]
        ex,ey=bx+(FX+45-bx)*q,by+(G-95-by)*q;R=128*(.35+.65*q)
        if al>0 and u>0:
            tornado(c,bx,by,ex,ey,R,f,al,False,1)
            # 원뿔 그림을 부리 쪽에서 바깥으로 계속 흘려보낸다
            yy,xx=np.mgrid[:hh,:w].astype(np.float32);ay=205-hh*.12
            ph=(f*.09)%1;out=0
            for o_ in(0,.5):
                pp=(ph+o_)%1;k=1.22**(pp-.5);wt=float(sm((1-abs(2*pp-1)-.5)*3+.5));t=cv2.remap(fx,8+(xx-8)/k+4*np.sin(yy*.08+f*1.1)*xx/w,ay+(yy-ay)+5*np.sin(xx*.05-f*.9)*xx/w,cv2.INTER_LINEAR);out=out+t*wt
            out=np.concatenate([np.clip(out[...,:3]*1.06,0,1),out[...,3:]],2);ln=np.hypot(ex-bx,ey-by);D(c,out,bx,by,8,ay,s=1,sx=max(.05,ln*1.06/w),sy=(.3+.62*q)*(1+.05*np.sin(f*1.4)),rot=np.rad2deg(np.arctan2(ey-by,max(1,ex-bx)))+3,al=al)
        enemy()
        if al>0 and u>0:
            tornado(c,bx,by,ex,ey,R,f,al,True,1)
            deb=feat+leaf[1:3]
            for j in range(11):  # 회오리를 타고 도는 깃털·잎
                s=(j/11+f*.022)%1;a=j*2.1+f*.5;r=R*(.2+1.05*s);l=deb[j%len(deb)];D(c,l,bx+(ex-bx)*s+np.sin(a)*r*.3,by+(ey-by)*s+np.cos(a)*r,l.shape[1]/2,l.shape[0]/2,s=.35+.45*s,rot=f*22+j*40,al=al*(1 if np.sin(a)>0 else .4))
            for j in range(3):puff(c,((f+j*5)%15)/15,ex-30,30+j+(f+j*5)//15,5)
        cast()
        k=(f-h-26)/20;burst(c,k,feat,9,16,195,1);ring(c,(f-h)/14,BL);ring(c,(f-h-26)/14,BL);puff(c,(f-h-27)/18,FX,8,11)
        if 0<=f-h<20 and not LY['on']:c[:]=np.roll(c,int(4*np.sin(f*2.6)),0)
    if LY['on']:return c
    if m in(1,4) and 0<=f-h<5:c=np.roll(c,int([8,-6,4,-3,0][f-h]),0)
    if m in(1,4) and 0<=f-h<3:c=c+.07*(1-(f-h)/3)
    im=Image.fromarray((np.clip(c,0,1)*255).astype(np.uint8));d=ImageDraw.Draw(im);d.text((18,12),T[m],font=Ft,fill='#fff3c0',stroke_width=3,stroke_fill='#10251a');d.rectangle((0,H-3,W,H),fill='#c9a85a');return np.array(im)
if __name__=='__main__':
    from multiprocessing import Pool
    ks=[(m,f) for m in range(6) for f in range(N)]
    with Pool(4) as q:R=dict(zip(ks,q.starmap(frame,ks,chunksize=8)))
    ff=subprocess.Popen(['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H*3}','-r','30','-i','-','-c:v','libx264','-crf','19','-pix_fmt','yuv420p','-movflags','+faststart',S+'out/attack_concept2.mp4'],stdin=subprocess.PIPE)
    for g in range(2):
        for rep in(1,1,2):
            for f in range(N):
                x=np.vstack([R[(g*3+j,f)] for j in range(3)]).tobytes()
                for _ in range(rep):ff.stdin.write(x)
    ff.stdin.close();ff.wait()
    for g in range(2):Image.fromarray(np.vstack([np.hstack([cv2.resize(R[(g*3+j,f)],(600,252),interpolation=cv2.INTER_AREA) for f in fs]) for j in range(3) for fs in((14,24,29,33),(36,40,46,56))])).save(S+f'out/c2_{g}.png')
