"""민들레 계열 기술 6개(1112x834 한 편에 두 줄로 찍은 영상) → 전투창 시트.
실행: python3 tools/art/new_attacks/higgsfield/dand.py . <출력 폴더> [seed1|rain1|seed2|slash2|slash3|storm3 ...]"""
import sys,json,os,cv2,numpy as np
import build as b
from scipy import ndimage as nd
P=1112/660;TOP=(0,424);H=410
MINT=np.float32([.62,.95,.76]);CREAM=np.float32([.98,.93,.80]);GOLD=np.float32([1,.84,.36])
sm=lambda x,a,c:(lambda u:u*u*(3-2*u))(np.clip((x-a)/(c-a),0,1))
V={}
def vid(p):
    if p not in V:V[p]=b.read(p)
    return V[p]
def row(p,r,n):return vid(p)[min(n,96)][TOP[r]:TOP[r]+H]
def matte(f,shadow=False,haze=1.,fam=None):
    """자주 배경을 뺀다. 반투명한 빛은 민트·크림·금빛 가운데 제 색으로 되돌리고, 어두운 먹선은 먹선으로 둔다."""
    x=f.astype(np.float32)/255;e=np.concatenate([x[14:34,:60].reshape(-1,3),x[14:34,-60:].reshape(-1,3),x[-34:-14,:60].reshape(-1,3),x[-34:-14,-60:].reshape(-1,3)]);bg=np.median(e,0);eb=min(bg[0],bg[2])-bg[1]
    ex=np.minimum(x[...,0],x[...,2])-x[...,1];t=np.clip(1-ex/eb,0,1);c=np.clip((x-(1-t[...,None])*bg)/np.maximum(t,.03)[...,None],0,1)
    d=c[...,0]-c[...,2];w1=sm(d,-.02,.12)[...,None];w2=sm(d,.17,.36)[...,None];F=MINT*(1-w1)+CREAM*w1;F=F*(1-w2)+GOLD*w2
    if fam is not None:F=np.broadcast_to(np.float32(fam),F.shape)
    a=np.clip((eb-ex)/(eb-(np.minimum(F[...,0],F[...,2])-F[...,1])),0,1);br=sm(c.max(2),.45,.75);op=sm(t,.80,.97)      # 불투명한 곳은 원래 색
    A=t*(1-br)+a*br;A=A*(1-op)+op;C=c*(1-br[...,None])+F*(.55+.45*c.max(2,keepdims=True))*br[...,None];C=C*(1-op[...,None])+np.clip(x,0,1)*op[...,None]
    A=np.clip((A-.07*haze)/(1-.07*haze),0,1);A=np.where(A<.9,A*np.clip(A/.25,0,1)**(.5*haze),A)
    if shadow:                                                                               # 바닥 그림자: 배경과 색은 같고 어둡기만 한 넓은 곳
        k=(x@bg)/(bg@bg);q=np.linalg.norm(x-k[...,None]*bg,axis=-1);s=((q<.10)&(k<.93)).astype(np.uint8);s=cv2.dilate(cv2.morphologyEx(s,cv2.MORPH_OPEN,np.ones((5,5))),np.ones((5,5)));s=cv2.GaussianBlur((s*(q<.16)).astype(np.float32),(3,3),0);A=A*(1-s)
    # 배경보다 붉거나 푸른 잡티
    k=np.clip(np.minimum(C[...,0],C[...,2])-C[...,1]-.02,0,1)*(1-op*.6);C=C.copy();C[...,0]-=k;C[...,2]-=k
    return np.dstack([np.clip(C,0,1)*A[...,None],A]).astype(np.float32)
def over(a,q):return a*(1-q[...,3:])+q[...,:3]
from bell import cut,put,dots,pop,sway
def main(q,x1=None):
    """몸만: 가장 큰 덩어리(와 x1 왼쪽의 작은 조각)."""
    a=q[...,3];k,lb,st,_=cv2.connectedComponentsWithStats((a>.35).astype(np.uint8));m=1+int(np.argmax(st[1:,4]));o=cv2.GaussianBlur(cv2.dilate((lb==m).astype(np.float32),np.ones((5,5))),(3,3),0)
    if x1:o[:,x1:]=0
    return q*o[...,None]
def rim(q,gy,hov):
    """전투 창(위 -121, 아래 87, 왼쪽 -166, 오른쪽 494) 끝에서 스러지게."""
    h,w=q.shape[:2];y=(np.arange(h)-gy)/P+b.G-hov;x=np.arange(w)/P-166;return (q*(np.clip((y+119.5)/8,0,1)*np.clip((85.5-y)/8,0,1))[:,None,None]*(np.clip((x+165)/8,0,1)*np.clip((493-x)/8,0,1))[None,:,None]).astype(np.float32)
def save(sid,sk,B,E,hit,foot,hov,D,DB,pr):
    """B 몸(없으면 그 칸은 효과 시트에 함께), E 효과(없으면 아직 안 나옴). 원본 좌표 그대로 1112x410."""
    cx,gy=foot;S=1/P;yt,yb=gy+(-121-b.G+hov)*P,gy+(87-b.G+hov)*P;bad={}
    for k,e in enumerate(E):
        if e is None:continue
        a=e[...,3]
        for nm,v in(('위',a[max(int(yt)+1,0)]),('아래',a[min(int(yb)-1,a.shape[0]-1)]),('왼쪽',a[:,1]),('오른쪽',a[:,-2])):
            if (v>.35).sum()>4:bad.setdefault(nm,[]).append((k,int((v>.35).sum())))
        E[k]=rim(e,gy,hov)
    print('잘림 검사',sid,sk,{k:f'{len(v)}칸 {v[0][0]}~{v[-1][0]} 최대 {max(x[1] for x in v)}px' for k,v in bad.items()} or '없음')
    for k,q in enumerate(B):
        if q is None:m=np.zeros((410,1112,4),np.float32);m[int(gy)-60:int(gy)-40,int(cx)-8:int(cx)+8]=.021;B[k]=m
    rel=next(k for k,e in enumerate(E) if e is not None);O=b.OUT.rstrip('/');os.makedirs(O+'/'+sid,exist_ok=True);p=f'{O}/{sid}/{sk}';Z=np.zeros((410,1112,4),np.float32);E=[Z if e is None else e for e in E]
    c,f=b.body([(q,S,(cx,gy),(0,b.G-hov)) for q in B],DB,p+'.webp');g,m=b.fx(E[rel:],S,D,((cx,gy),(0,b.G-hov)),p+'_vfx.webp');n=c['frames'];assert max(5*g['frame_width'],(g['frames']+4)//5*g['frame_height'])<=4096,(g['frame_width'],g['frame_height'])
    c.update(seconds=n/20,release=round(rel/n,4),impact=round(hit/n,4),sync_hit=True,sized=True,effect=dict(g,start_frame=rel,impact_frame=hit-rel,keep_on_miss=True),presentation=pr);json.dump([c,dict(f,fx=m)],open(p+'.json','w'),default=lambda o:o.item());print(sid,sk,'칸',n,'발사',rel,'명중',hit)
    V=[]
    for k in np.linspace(0,n-1,24).round().astype(int):
        q=B[k];o=over(np.full((410,1112,3),(.27,.46,.24),np.float32),q*(q[...,3:]>.03));o=over(o,E[k]);cv2.circle(o,(int(cx+328*P),int(gy-61*P)),7,(1,.2,.1),2);o=(o[max(int(yt),0):int(yb)]*255).clip(0,255).astype(np.uint8)[...,::-1].copy();cv2.putText(o,str(k),(8,34),0,1.1,(255,255,255),2);V.append(cv2.resize(o,(500,157),interpolation=cv2.INTER_AREA))
    cv2.imwrite(p+'_see.png',np.vstack([np.hstack(V[i:i+4]) for i in range(0,24,4)]))
def minty(q,x0=0,x1=1112):
    """바람에 비친 보라를 민트로, 분홍빛 홀씨를 크림색으로."""
    a=q[...,3:];c=q[...,:3]/np.maximum(a,1e-3);r,g,bl=c[...,:1],c[...,1:2],c[...,2:];L=c.max(2,keepdims=True);X=np.arange(q.shape[1])[None,:,None];on=((X>=x0)&(X<x1)).astype(np.float32)
    v=np.clip((bl-g+.03)/.05,0,1)*np.clip((L-.35)/.15,0,1)*np.clip((L-c.min(2,keepdims=True)-.05)/.07,0,1)*on;c=c*(1-v)+np.minimum(MINT*(.35+.75*L),1)*v
    pk=np.clip((r-g-.03)/.05,0,1)*np.clip((bl/np.maximum(g,.05)-.70)/.1,0,1)*np.clip((L-.6)/.15,0,1)*on;c=c*(1-pk)+np.concatenate([r,np.maximum(g,r*.955),np.clip(bl,r*.80,r*.9)],2)*pk;return np.dstack([c*a,a]).astype(np.float32)
def warp(q,mx,my):return cv2.remap(q,mx.astype(np.float32),my.astype(np.float32),cv2.INTER_CUBIC,borderValue=0).clip(0,1)
YY,XX=np.mgrid[:H,:1112].astype(np.float32)
def squash(y,yt=None,to=40.,y0=130.,yb=None,tb=373.,y1=335.):
    """창 위·아래로 넘치는 바람만 부드럽게 눌러 담는다(몸이 있는 y0~y1은 그대로)."""
    o=y.copy()
    if yt is not None:d=np.clip((y0-y)/(y0-to),0,None);o=np.where(y<y0,y0-(y0-to)*(d+((y0-yt)/(y0-to)-1)*d*np.minimum(d,1.)),o)
    if yb is not None:d=np.clip((y-y1)/(tb-y1),0,None);o=np.where(y>y1,y1+(tb-y1)*(d+((yb-y1)/(tb-y1)-1)*d*np.minimum(d,1.)),o)
    return o
def shrink(k,C,xa,xb):
    """상대 쪽(xb 오른쪽)만 C를 중심으로 k배로 줄여 창 안에 담는다."""
    z=1+(1/k-1)*sm(XX,xa,xb);return C[0]+(XX-C[0])*z,C[1]+(YY-C[1])*z
FADE=(np.clip(YY/26,0,1)*np.clip((H-1-YY)/26,0,1)*np.clip((1111-XX)/30,0,1))[...,None]      # 영상 끝에서 잘린 조각은 스러지게
def mark(f,n,cx=840,cy=221):
    """목표점에 그려진 민들레: 대와 십자 살은 메우고, 꽃은 바람이 감아 들 때(35~38칸)에야 피어나게 한다."""
    d=np.hypot(XX-cx,YY-cy);m=((np.abs(YY-cy)<=6)&(np.abs(XX-cx)<78)&(d>45))|((np.abs(XX-cx)<=6)&(YY>cy-70)&(YY<cy-43))|((np.abs(XX-cx)<=11)&(YY>cy+34)&(YY<cy+112)&(d>44));bg=np.median(f[150:290,700:1090].reshape(-1,3),0) if n<30 else np.median(np.concatenate([f[14:40,560:].reshape(-1,3)]),0);v=float(np.clip((n-34)/4,0,1))
    o=f.astype(np.float32) if n<=32 else cv2.inpaint(f,cv2.dilate(m.astype(np.uint8),np.ones((3,3))),4,cv2.INPAINT_TELEA).astype(np.float32);k=np.clip((50-d)/3,0,1)*(1-v)
    if n<=32:k=np.maximum(k,cv2.dilate(m.astype(np.float32),np.ones((5,5))))
    k=k[...,None];return (o*(1-k)+bg*k).clip(0,255).astype(np.uint8)
DISC=((840,270),(840,281))
HEAD=({50:(815,239,828,297),52:(822,252,840,306),54:(840,298,840,298),56:(842,308,842,308),62:(832,191,825,250),64:(833,201,827,255),66:(832,233,823,290),68:(834,239,825,295),70:(837,260,837,270),72:(837,262,837,270)},{74:(840,196,840,258),75:(840,198,840,260),76:(841,212,840,272),77:(843,227,841,283)})
def nodisc(f,r,n):
    """1단계 영상: 목표 자리를 알려 주던 회색 원판만 지운다. HEAD는 원판에 겹친 홀씨(머리 가운데, 대 끝)라 그대로 남긴다."""
    if n in((74,75,76,77),(78,79,80,81))[r]:return f
    x,y=DISC[r];R=np.hypot(XX-x,YY-y);k=(f.min(2)>165)&(R>27)&(n>((77,81)[r]))
    if n in HEAD[r]:
        a,b_,c,d=HEAD[r][n];k|=np.hypot(XX-a,YY-b_)<31.5;t=np.clip(((XX-a)*(c-a)+(YY-b_)*(d-b_))/max((c-a)**2+(d-b_)**2,1),0,1);T=row('dand1.mp4',r,95).astype(np.int16);k|=(np.hypot(XX-a-t*(c-a),YY-b_-t*(d-b_))<5)&(np.abs(f.astype(np.int16)-T).max(2)>30)
    f=f.copy();f[(R<36)&~k]=np.median(f[y-60:y+60,x-60:x+60].reshape(-1,3),0);return f
def zoom(q,s0,d0,k,xa,xb,pad=0):
    """xb 오른쪽을 원본의 s0가 d0에 오도록 k배로 옮긴다(xa~xb에서 부드럽게 이어진다)."""
    v=sm(XX,xa,xb);return warp(q,XX*(1-v)+v*(s0[0]+(XX-d0[0])/k),YY*(1-v)+v*(s0[1]+(YY-d0[1])/k)+pad)
def seed1():
    """홀씨 세례(1단계): 볼을 부풀려 홀씨를 불어 보낸다. 영상 그대로."""
    gy,cx=327,280;C=(cx+328*P,gy-61*P);I=[0,1,2,3,4,5,6,8,9,10,11,12,13,14,16,17,19,20,22,23,25,26,28,30,31,33,35,36,38,40,42,44,46,48,50,52,54,56,58,60,62,64,66,68,70,72,74,75,76,77,78,80,81,83,84,86,88,90,92,94,96];st=I.index(6);hit=I.index(74);B,E=[],[];v=sm(XX,378,390)[...,None];fd=(np.clip(YY/8,0,1)*(1-sm(YY,325,388)))[...,None]
    for k,n in enumerate(I):
        f=nodisc(row('dand1.mp4',0,n),0,n);w=float(sm(n,20,44));z=1-.26*w;q=minty((matte(f)*fd*v).astype(np.float32));q=q*(1-(np.hypot(XX-840,YY-270)<40)*(q[...,3]<.15))[...,None].astype(np.float32);q=warp(q,(XX-w*(C[0]-.74*840))/z,(YY-w*(C[1]+8-.74*270))/z);q=(q+matte(f,True)*(1-v)*(1-q[...,3:])).astype(np.float32);E.append(q if k>=st else None);B.append(q if k<st else None)
    save('mudball','mud_splash',B,E,hit,(cx,gy),5,1.24,1.4,dict(field_flash=.08,shake=3.0,shake_time=.16))
def rain1():
    """홀씨비(1단계 숨은 기술): 우산을 타고 떠올라 상대 위에서 홀씨를 내린다. 영상 그대로."""
    gy,cx=325,280;I=[0,3,6,9,12,16,20,24,26,27,28,29,30,31,32,33,34,35,36,37,38,40,41,42,43,44,45,46,48,49,50,51,52,54,55,56,57,58,60,61,62,63,64,65,66,68,69,70,71,72,74,75,76,77,78,79,80,82,83,84,86,88,90,92,94,96];st=I.index(9);hit=I.index(78);B,E=[],[];v=sm(XX,440,470)[...,None];top=sm(YY,40,84)[...,None]
    for k,n in enumerate(I):f=nodisc(row('dand1.mp4',1,n),1,n);q=(matte(f,True)*(1-v)+minty(matte(f))*FADE*top*v).astype(np.float32);q=q*(1-(np.hypot(XX-838,YY-281)<40)*(q[...,3]<.15))[...,None].astype(np.float32);E.append(q if k>=st else None);B.append(q if k<st else None)
    save('mudball','mud_shower',B,E,hit,(cx,gy),5,1.24,1.4,dict(field_flash=.10,shake=3.5,shake_time=.18))
def seed2():
    """홀씨 세례(2단계): 지팡이를 크게 돌려 바람을 감고 내지르면, 홀씨를 실은 바람 띠가 굽이쳐 가 상대를 휘감고 터진다."""
    gy,cx=322,295;C=(cx+328*P,gy-61*P);I=[0,2,4,5,6,7,8,9,10,11,12,14,16,18,20,23,26,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,52,54,56,58,60,62,64,66,68,70,73,76,79,83,88,92,96];st=I.index(5);hit=I.index(45);B,E=[],[];sx,sy=shrink(.80,C,560,740)
    X=XX;Y=YY
    for k,n in enumerate(I):
        q=matte(mark(row('dand2.mp4',0,n),n)) if n<=45 else matte(row('dand2.mp4',0,n))*FADE
        q=minty(q,0,1112);
        if n>=8 and n<37:q=warp(q,XX,np.where(XX<600,squash(YY,14.,yb=404.,tb=368.,y1=332.),YY))
        if n>=28:q=warp(q,sx,sy)
        if n>=60:q=q*(1-(X>560)*float(np.clip((n-62)/20,0,1)))[...,None].astype(np.float32)
        E.append(q if k>=st else None);B.append(q if k<st else None)
    save('mudlump','mud_splash',B,E,hit,(cx,gy),3,1.24,1.4,dict(field_flash=.15,shake=6.0,shake_time=.25))
def slash2():
    """질풍 격참(2단계): 바람을 타고 달려들어 한 바퀴 크게 베고, 벤 자리에서 홀씨가 터진 뒤 폴짝 돌아온다."""
    gy,cx=320,295;C=(cx+328*P,gy-61*P);I=[0,2,3,4,5,6,7,9,11,13,15,17,19,21,23,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,48,50,52,54,56,58,60,62,64,65,66,67,68,69,70,71,72,73,74,75,76,78,80,82,84,87,90,93,96];st=I.index(4);hit=I.index(37);B,E=[],[]
    for k,n in enumerate(I):
        q=minty(matte(row('dand2.mp4',1,n)))
        if n>=46:q=q*np.maximum(FADE,((np.abs(XX-740)<130)&(YY>120)&(YY<340))[...,None])
        if n>=30:q=warp(q,XX,squash(YY,8.,to=40.,y0=135.,yb=409.,tb=370.,y1=334.))
        E.append(q if k>=st else None);B.append(q if k<st else None)
    save('mudlump','mud_hug',B,E,hit,(cx,gy),3,1.24,1.4,dict(field_flash=.20,shake=8.0,shake_time=.30))
def cols(q):
    a=q[...,3];c=q[...,:3]/np.maximum(a[...,None],1e-3);return a,c[...,0],c[...,1],c[...,2]
def slash3():
    """질풍 격참(3단계): 영상 그대로. 창 위아래로 넘치는 바람만 눌러 담고, 꽃이 터질 때만 조금 줄여 담는다."""
    gy,cx=322,273;I=[0,2,4,6,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,60,62,64,66,68,70,72,74,76,80,84,88,92,96,96];st=I.index(6);hit=I.index(50);B,E=[],[]
    for k,n in enumerate(I):
        q=minty(matte(row('dand3.mp4',0,n)))
        if 9<=n<=41:q=warp(q,XX,squash(YY,4.,to=40.,y0=112.,yb=406.,tb=370.,y1=334.))
        if n>=9:q=q*(sm(XX,0,70)*(1-sm(XX,1050,1108)))[...,None].astype(np.float32)
        if n>=50:q=zoom(q*FADE,(819,190),(822,np.interp(n,[50,52],[190,202])),float(np.interp(n,[49,52],[1,.86])),640,780);q=q*np.maximum((sm(YY,28,62)*(1-sm(YY,342,373))),1-sm(XX,640,700))[...,None].astype(np.float32)
        E.append(q if k>=st else None);B.append(q if k<st else None)
    save('mudgiant','mud_hug',B,E,hit,(cx,gy),3,1.23,1.4,dict(field_flash=.26,shake=10.0,shake_time=.40))
PAD=80;FT={}
def tall(q):
    """활짝 핀 꽃과 꽃잎이 영상 위로 잘린 만큼(위 80줄)을 같은 꽃의 아래쪽을 반 바퀴 돌려 이어 그린다."""
    a,r,g,bl=cols(q);m=(np.clip((r-g+.02)/.05,0,1)*np.clip((a-.05)/.1,0,1))[...,None];y_=(q*m+np.float32([.80,.85,.62,1])*np.minimum(q[...,3:],.26)*(1-m)).astype(np.float32);best=(9,None);cx=811.;X0_=slice(520,1100,3);yy,xx=np.mgrid[4:34:3,520:1100:3].astype(np.float32);T=q[4:34:3,520:1100:3]
    f=lambda x,y,cy,ky,e,d:(lambda u,w:(cx+u*np.cos(d)-w*np.sin(d),cy+e*(u*np.sin(d)+w*np.cos(d))))(-(x-cx),-(y-cy)/(e*ky))
    for cy in range(84,130,5):
        for ky in(1.,1.12,1.25,1.4):
            for e in(.55,.7,.9):
                for d in np.radians(range(-10,11,2)):
                    u,w=f(xx,yy,cy,ky,e,d);l=float(np.abs(cv2.remap(y_,u.astype(np.float32),w.astype(np.float32),1)-T).mean())
                    if l<best[0]:best=(l,(cy,ky,e,d))
    y,x=np.mgrid[-PAD:H,:1112].astype(np.float32);u,w=f(x,y,*best[1]);z=cv2.remap(y_,u.astype(np.float32),w.astype(np.float32),cv2.INTER_LINEAR);v=sm(y,3,13)[...,None];return (np.pad(q,((PAD,0),(0,0),(0,0)),mode='edge')*v+z*(1-v)).astype(np.float32)
def storm3():
    """천풍 대폭풍(3단계): 영상 그대로. 솟는 꽃기둥을 상대 발밑에 맞추고 창 높이에 맞게 담는다."""
    gy,cx=320,273;C=(cx+328*P,gy-61*P);I=[0,3,6,9,12,14,16,18,20,22,24,26,28,30,32,34,36,38,40,41,42,43,44,45,46,47,48,49,50,51,52,54,56,58,60,62,64,66,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,84,86,88,90,92,94,96,96,96];st=I.index(12);hit=I.index(74);B,E=[],[]
    for k,n in enumerate(I):
        q=minty(matte(row('dand3.mp4',1,n)))
        if n<42:q=(q*(1-(YY<14)*(XX>300))[...,None]).astype(np.float32)
        if n>=42:
            q=q*(1-sm(XX,1080,1110))[...,None].astype(np.float32);z=tall(q) if 70<=n<=84 else np.pad(q*np.clip((YY-2)/16,0,1)[...,None],((PAD,0),(0,0),(0,0)));k_=float(np.interp(n,[69,72],[.90,.76]))
            if n<69:q=zoom(z.astype(np.float32),(811,325),(C[0],gy),k_,520,650,PAD)
            else:                                                                            # 빛줄기가 사라진 뒤에는 몸과 효과를 나눠 효과만 고르게 줄인다
                m=(q[...,3]>.5).astype(np.uint8);m[:,520:]=0;N,L,s_,_=cv2.connectedComponentsWithStats(cv2.morphologyEx(m,cv2.MORPH_OPEN,np.ones((3,3))));m=cv2.GaussianBlur(cv2.dilate((L==1+np.argmax(s_[1:,4])).astype(np.uint8),np.ones((7,7))).astype(np.float32),(3,3),0)[...,None];z[PAD:]*=1-m;e=warp(z.astype(np.float32),811+(XX-C[0])/k_,325+(YY-gy)/k_+PAD);q=(q*m+e*(1-q[...,3:]*m)).astype(np.float32)
        E.append(q if k>=st else None);B.append(q if k<st else None)
    save('mudgiant','mudslide',B,E,hit,(cx,gy),3,1.23,1.4,dict(field_flash=.32,shake=14.0,shake_time=.55))
AT=dict(seed1=('mudball','mud_splash'),rain1=('mudball','mud_shower'),seed2=('mudlump','mud_splash'),slash2=('mudlump','mud_hug'),slash3=('mudgiant','mud_hug'),storm3=('mudgiant','mudslide'))
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    K=sys.argv[3:] or list(AT)
    with ProcessPoolExecutor(3) as x:list(x.map(eval,[f'{k}' for k in K])) if 0 else [f.result() for f in [x.submit(globals()[k]) for k in K]]
    Q,Z=[json.load(open(b.REPO+'data/'+f)) for f in('spirit_previews.json','spirit_sizes.json')]
    for k in K:i,s=AT[k];c,f=json.load(open(b.OUT+f'{i}/{s}.json'));Q[i].setdefault('casts',{})[s]=c;Z[i].setdefault('casts',{})[s]=f
    open(b.OUT+'spirit_previews.json','w').write(json.dumps(Q,ensure_ascii=False,indent='\t')+'\n');json.dump(Z,open(b.OUT+'spirit_sizes.json','w'),ensure_ascii=False,separators=(',',':'))
