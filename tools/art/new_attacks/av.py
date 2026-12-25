import cv2,numpy as np,subprocess,sys
from PIL import Image,ImageDraw,ImageFont
S=__import__('os').environ['WALK_TMP']+'/';A='/home/user/spirits/assets/';W,H=(1158,420) if __import__('os').environ.get('SHEET') else (1000,420);G=330;PX,FX=(291,866) if W>1000 else (215,790)

LY={'on':False,'body':None}   # 시트로 뽑을 때: 몸은 LY['body']에 따로 그리고 상대·그림자·글자는 뺀다
def BD(c):return LY['body'] if LY['on'] else c
def L(p):
    a=np.array(Image.open(p).convert('RGBA')).astype(np.float32)/255;a[...,:3]*=a[...,3:];return a
bg=cv2.resize(np.array(Image.open(A+'battle/bg_grass.png').convert('RGB')),(W,W))[200:200+H].astype(np.float32)/255*.8
Ft=ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc',30)
cl=lambda x:float(np.clip(x,0,1));ease=lambda x:1-(1-cl(x))**3;sm=lambda x:cl(x)**2*(3-2*cl(x))
def D(c,im,x,y,ax,ay,s=1,sx=1,sy=1,rot=0,al=1,add=0):
    """im의 (ax,ay)를 화면 (x,y)에 놓는다"""
    if al<=.01 or s<=.01:return
    t=np.deg2rad(rot);co,si=np.cos(t),np.sin(t);m=np.float32([[co*s*sx,-si*s*sy,0],[si*s*sx,co*s*sy,0]]);m[:,2]=[x-m[0,0]*ax-m[0,1]*ay,y-m[1,0]*ax-m[1,1]*ay]
    q=cv2.warpAffine(im,m,(W,H),flags=cv2.INTER_LINEAR if s>.6 else cv2.INTER_AREA)*al
    c[:]=c*(1-q[...,3:]*(1-add))+q[...,:3]
def comp(im):
    n,l,s,ct=cv2.connectedComponentsWithStats((im[...,3]>.25).astype(np.uint8));o=[]
    for j in np.argsort(-s[1:,4])+1:
        x,y,w,h,a=s[j]
        if a<60:continue
        q=im[y:y+h,x:x+w]*(l[y:y+h,x:x+w]==j)[...,None];o.append(q)
    return o
KF=[('grass_bean',0,'pebble','새싹콩 · 새싹 발사'),('grass_bean',1,'boulder','덩굴콩 · 덩굴채찍'),('grass_bean',2,'earthgiant','세계수콩 · 세계수의 힘'),('wind_hawk',0,'breezebird','삐약호크 · 바람 날갯짓'),('wind_hawk',1,'stormhawk','질풍매 · 질풍 가르기'),('wind_hawk',2,'thundereagle','폭풍수호매 · 폭풍 강습')]
Z={('grass_bean',0):.62,('grass_bean',1):.62,('grass_bean',2):.62,('wind_hawk',0):.66,('wind_hawk',1):.6,('wind_hawk',2):.6}
def trim(a):
    ys,xs=np.nonzero(a[...,3]>.1);return a[ys.min():ys.max()+1,xs.min():xs.max()+1]
foe=trim(L(A+'portraits/torchimp.png'))
P=[]
for n,r,i,t in KF:
    b=L(f'{S}atk/{n}_{r}_body.png');p=S+f'cut/clean/{n}_{r}.png';P.append(dict(n=n,r=r,t=t,body=b,idle=L(p),fx=L(f'{S}atk/{n}_{r}_fx.png') if (n,r)!=('grass_bean',1) else None,z=Z[(n,r)]*1.05))
P[0]['parts']=comp(P[0]['fx']);P[3]['parts']=comp(P[3]['fx']);leaf=[q for q in comp(P[2]['fx'])[1:9]];feat=[q for q in comp(P[4]['fx'])[1:4]]
HIT=[34,30,36,33,31,36];N=84
def burst(c,k,parts,seed,n=10,R=150,s0=.55):
    if k<0 or k>1:return
    g=np.random.RandomState(seed)
    for j in range(n):
        q=parts[j%len(parts)];an=g.uniform(0,6.28);d=ease(k)*R*g.uniform(.5,1.1);D(c,q,FX+np.cos(an)*d,G-85+np.sin(an)*d*.75+k*k*45,q.shape[1]/2,q.shape[0]/2,s=s0*g.uniform(.6,1.1),rot=g.uniform(0,360)+k*200,al=1-sm((k-.45)/.55))
def ring(c,k,col):
    if 0<=k<=1:
        o=np.zeros((H,W),np.float32);cv2.circle(o,(FX,G-85),int(25+95*ease(k)),1,max(1,int(16*(1-k))),cv2.LINE_AA);o=cv2.GaussianBlur(o,(0,0),2.5);c[:]=c+o[...,None]*np.float32(col)*(1-k)*.8
def caster_x(m,f):
    u=f-20;back=62 if m!=1 else 54;o=1-sm((f-back+12)/12)
    return PX+(0 if u<0 or f>=back else (FX-PX-330)*ease(u/6)*o if m==1 else 70*ease(u/8)*o if m==5 else 55*ease(u/6)*o if m==4 else 0)
def frame(m,f):
    p=P[m];c=bg.copy();h=HIT[m];z=p['z'];n,r=p['n'],p['r'];bird=n=='wind_hawk'
    SHX=caster_x(m,f);
    for x in(() if LY['on'] else (int(SHX),FX)):
        e=np.zeros((H,W),np.float32);cv2.ellipse(e,(x,G),(72,13),0,0,360,.35,-1);c*=1-cv2.GaussianBlur(e,(0,0),4)[...,None]
    # 맞는 쪽
    k=f-h;kn=0
    if k>=0:kn=(34*ease(k/4) if k<4 else 34*(1-sm((k-4)/16)))
    fo=foe[:,::-1];fz=175/foe.shape[0];sh=np.sin(k*2.4)*7*max(0,1-k/14) if k>=0 else 0
    fi=fo.copy()
    if 0<=k<7:w=.75*(1-k/7);fi[...,:3]=fi[...,:3]*(1-w)+fi[...,3:]*w
    if not LY['on']:D(c,fi,FX+kn+sh,G,fo.shape[1]/2,fo.shape[0],s=fz,rot=kn*.25,sy=1+.012*np.sin(f*.2))
    # 시전자: 숨쉬기 → 웅크림 → 발사 자세 → 복귀
    a0,a1,a2=8,20,23;back=62 if m!=1 else 54
    dx=dy=rot=0;sx=sy=1;pose='idle'
    if f<a0:sy=1+.015*np.sin(f*.5)
    elif f<a1:u=sm((f-a0)/(a1-a0));sx,sy=1+.1*u,1-.14*u;dx=-24*u;rot=-7*u
    elif f<back:
        pose='body';u=f-a1;v=np.exp(-u*.22)*np.cos(u*.75);sx,sy=1+.16*v,1-.10*v;dx=14*ease(u/4)*(1-sm((f-back+10)/10));rot=3*v
        if m==1:dx=(FX-PX-330)*ease(u/6)*(1-sm((f-back+12)/12))
        if m==5:dx=70*ease(u/8)*(1-sm((f-back+12)/12));dy=-26*np.sin(np.pi*cl(u/(back-a1)))
        if m==4:dx=55*ease(u/6)*(1-sm((f-back+12)/12));dy=-20*np.sin(np.pi*cl(u/(back-a1)))
        if m==3:dy=-14*abs(np.sin(u*.42))
        if m in(0,3) and u<18:dx-=5*max(0,np.sin(u*1.05))
    else:u=cl((f-back)/10);v=np.exp(-(f-back)*.3)*np.cos((f-back)*.8);sx,sy=1-.07*v,1+.07*v
    im=p['body'] if pose=='body' else p['idle']
    AX={0:115,1:165,2:180,3:130,4:190,5:255}[m] if pose=='body' else im.shape[1]/2
    X,Y=PX+dx,G+dy-(14 if bird and r>0 else 0)
    if m==1 and pose=='body':
        u=f-a1;rv=ease((u-1)/9)*(1-sm((f-back+9)/9));edge=300+rv*290;w=np.clip((edge-np.arange(im.shape[1]))/18,0,1)[None,:,None]
        im=im*w.astype(np.float32)
        if 4<u<13:
            for j in(2,1):D(c,p['body']*np.float32([[[.8,1,.8,.8]]]),X-10*j,Y,AX,im.shape[0],s=z,sx=sx,sy=sy,rot=rot-9*j*(1-rv*.6),al=.18*rv)
        rot+=(1-rv)*-6
    if f>=a0 and f<a1+4 and m in(2,5,4,3,0,1):  # 기 모으기: 빛 고리
        u=(f-a0)/(a1+4-a0);o=np.zeros((H,W),np.float32);cv2.ellipse(o,(int(X),G),(int(105*(1-u*.5)),int(24*(1-u*.5))),0,0,360,1,3,cv2.LINE_AA);c+=cv2.GaussianBlur(o,(0,0),2)[...,None]*np.float32([.6,1,1] if bird else [.7,1,.5])*np.sin(np.pi*cl(u))*.9
    D(BD(c),im,X,Y,AX,im.shape[0],s=z,sx=sx,sy=sy,rot=rot)
    u=f-a1;fx=p['fx'];T=(170,255,120) if not bird else (150,235,255);col=np.float32(T)/255
    if m==0:
        sp=p['parts'][:2]
        for j in range(4):
            q=cl((f-a1-1-j*4)/11)
            if 0<q<1:
                x0,y0=PX+88,G-105;x=x0+(FX-20-x0)*q;y=y0+(-32 if j%2 else 14)*np.sin(np.pi*q)*1.2+q*15;b=sp[j%2]
                D(c,b,x,y,b.shape[1]*.7,b.shape[0]/2,s=1.05*min(1,.4+q*3),rot=(-12 if j%2 else 10)*(1-2*q)+np.sin(f*.9+j)*8)
                for w in range(2):
                    l=p['parts'][2+(j+w)%max(1,len(p['parts'])-2)];D(c,l,x-55-35*w,y+np.sin(f*.6+w*2+j)*16,l.shape[1]/2,l.shape[0]/2,s=.6,rot=f*17+w*90,al=.85)
        for j in range(4):burst(c,(f-h-j*4)/18,p['parts'],j,5,95,.6)
        ring(c,(f-h)/12,col)
    if m==1:
        burst(c,(f-h)/22,leaf,3,11,135,.75);ring(c,(f-h)/12,col)
        if 0<=f-h<9:
            q=(f-h)/9;o=np.zeros((H,W),np.float32);cv2.ellipse(o,(FX-15,G-85),(100,58),-24,-150+140*ease(q),20,1,int(16*(1-q))+1,cv2.LINE_AA);c+=cv2.GaussianBlur(o,(0,0),2)[...,None]*col*(1-q)
    if m==2 and u>0:
        # 손에서 나온 줄기가 소용돌이를 밀고 나간다
        q=ease((u-1)/15);hx,hy=X+95,Y-118;al=1-sm((f-h-10)/12);cx=hx+90+(FX-hx-90)*q;w=fx.shape[1];C=(205,95)
        rib=fx.copy();rib[:,120:]*=np.clip(1-(np.arange(w-120)/40),0,1)[None,:,None].astype(np.float32)
        ln=min(215,max(20,cx-hx-30));tx=cx-30-ln
        D(c,rib,tx,hy+q*18,0,118,s=1,sx=ln/125,sy=1+.12*np.sin(f*.7),al=al*cl(u/4));D(c,rib[::-1],tx+25,hy+q*18,0,rib.shape[0]-118,s=.8,sx=ln/125,sy=1-.15*np.sin(f*.7),al=al*.6*cl(u/4))
        for e in range(4):l=leaf[e];D(c,l,cx-60-60*e+np.sin(f*.5+e)*10,hy+q*18+np.sin(f*.45+e*1.7)*48,l.shape[1]/2,l.shape[0]/2,s=.8,rot=f*13+e*80,al=al*cl(u/6))
        yy,xx=np.mgrid[:fx.shape[0],:w];d=np.hypot(xx-C[0],yy-C[1]);vo=fx*np.clip((108-d)/14,0,1)[...,None].astype(np.float32)
        g=(.45+.65*q)*(1+.35*sm((f-h)/14))
        D(c,vo,cx,hy+q*22,*C,s=g,rot=f*19,al=al);D(c,vo,cx,hy+q*22,*C,s=g*.62,rot=f*30+90,al=al*.75)
        burst(c,(f-h)/24,leaf,8,14,175,.9);ring(c,(f-h)/14,col)
    if m==3 and u>0:
        big=p['parts'][0]
        for j in range(3):
            q=cl((f-a1-1-j*5)/13)
            if 0<q<1:x=PX+85+(FX-10-PX-85)*q;D(c,big,x,G-108+np.sin(q*6+j)*8+q*14,big.shape[1]/2,big.shape[0]/2,s=.35+.5*q,sx=1+.12*np.sin(f*1.1+j),rot=np.sin(f*.7+j)*6,al=min(1,(1-q)*5))
        q=cl((f-h)/16)
        if f>=h:D(c,big,FX,G-85,big.shape[1]/2,big.shape[0]/2,s=.85+.35*ease(q),rot=q*40,al=1-sm(q))
        burst(c,(f-h)/24,p['parts'][1:],4,9,140,.8);ring(c,(f-h)/12,col)
    if m==4 and u>0:
        q=cl((u-1)/11);big=fx;x0=X+80
        for j in(3,2,1,0):
            qq=cl(q-j*.07)
            if 0<qq and f<h+4:D(c,big,x0+(FX+20-x0)*qq,Y-85+qq*12,big.shape[1]*.6,big.shape[0]/2,s=.5+.45*ease(qq),rot=-14+18*qq,al=(1,.35,.2,.1)[j]*(1-sm((f-h)/4)))
        if 0<=f-h<16:
            k2=(f-h)/16
            D(c,big,FX+10+30*k2,G-88,big.shape[1]*.6,big.shape[0]/2,s=1.0+.25*k2,rot=6,al=(1-k2)*.9);D(c,big[::-1],FX+10+20*k2,G-88,big.shape[1]*.6,big.shape[0]/2,s=.85+.25*k2,rot=-10,al=(1-k2)*.6*cl((f-h)/3))
        burst(c,(f-h)/24,feat,5,9,145,.9);ring(c,(f-h)/12,col)
    if m==5 and u>0:
        q=ease((u-1)/14);al=1-sm((f-h-12)/12);bx,by=X+62,Y-112;w=fx.shape[1];hh=fx.shape[0];t=fx.copy()
        yy,xx=np.mgrid[:hh,:w].astype(np.float32);sw=4*(xx/w);t=cv2.remap(fx,xx+3*np.sin(yy*.09+f*1.3)*xx/w,yy+sw*np.sin(xx*.06-f*1.1),cv2.INTER_LINEAR)
        ln=(FX+55-bx)*q;D(c,t,bx,by,8,205-hh*.12,s=1,sx=max(.05,ln/w),sy=(.3+.62*q)*(1+.05*np.sin(f*1.4)),rot=9,al=al*cl(u/3))
        burst(c,(f-h)/26,[l for l in P[3]['parts'][1:]]+feat,9,14,180,.95);ring(c,(f-h)/14,col);ring(c,(f-h-5)/14,col)
    if LY['on']:return c
    if 0<=f-h<5 and m in(2,5):c=np.roll(c,int([9,-7,5,-3,0][f-h]),0)
    if 0<=f-h<3:c=c+.07*(1-(f-h)/3)
    im=Image.fromarray((np.clip(c,0,1)*255).astype(np.uint8));d=ImageDraw.Draw(im);d.text((18,12),p['t'],font=Ft,fill='#fff3c0',stroke_width=3,stroke_fill='#10251a');d.rectangle((0,H-3,W,H),fill='#c9a85a');return np.array(im)
if __name__=='__main__':
    pg=int(sys.argv[1]);F=[np.vstack([frame(pg*3+j,f) for j in range(3)]) for f in range(N)]
    ff=subprocess.Popen(['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H*3}','-r','30','-i','-','-c:v','libx264','-crf','18','-pix_fmt','yuv420p',S+f'out/atk{pg}.mp4'],stdin=subprocess.PIPE)
    for rep in(1,1,2):
        for f in F:
            for _ in range(rep):ff.stdin.write(f.tobytes())
    ff.stdin.close();ff.wait()
    Image.fromarray(np.vstack([np.hstack([cv2.resize(F[f][j*H:j*H+H],(480,202),interpolation=cv2.INTER_AREA) for f in(17,25,30,34,38,44)]) for j in range(3)])).save(S+f'out/atk{pg}.png')
