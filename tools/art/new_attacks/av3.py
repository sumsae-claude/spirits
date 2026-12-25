"""질풍매 질풍 가르기 3차: 떠올라 날갯짓 → 숙이며 빛 모으기 → 충격파를 두른 돌진 → 섬광 → 하늘에서 착지"""
import cv2,numpy as np,subprocess
from PIL import Image,ImageDraw
from av2 import *
import av2
N3=118;UP0,LEAN,DASH,HIT,RET,LAND=14,46,55,61,84,100
def use(k):
    global B,I,Z4,AX,AY,FL,BK
    B,I,Z4=P[k]['body'],P[k]['idle'],P[k]['z'];AX,AY=((205,190),(265,190))[k-4]
    # 어깨 위치와 날개 범위: 왼쪽(x, 폭, 아래 한계), 오른쪽(x, 폭, 아래 한계) / 부리 위치
    FL=((165,165,205,250,160,230),(240,240,215,350,150,195))[k-4];BK=((30,-40),(48,-34))[k-4]
use(4)
def flap(v):
    """어깨에서 멀수록 크게 움직여 날개를 퍼덕인다. v>0이면 날개를 내린다"""
    v=float(v);h,w=B.shape[:2];pad=70;b=cv2.copyMakeBorder(B,pad,pad,pad,pad,cv2.BORDER_CONSTANT);yy,xx=np.mgrid[:h+2*pad,:w+2*pad].astype(np.float32);x,y=xx-pad,yy-pad
    dl=np.clip((FL[0]-x)/FL[1],0,1.3)**1.35*np.clip((FL[2]-y)/40,0,1);dr=np.clip((x-FL[3])/FL[4],0,1.3)**1.35*np.clip((FL[5]-y)/25,0,1)
    return cv2.remap(b,xx+(dl*10+dr*-10)*abs(v),yy-(dl*88+dr*74)*v,cv2.INTER_LINEAR),pad
def shell(c,x,y,s,al,f):
    """몸을 감싸는 음속 충격파: 앞이 둥글고 뒤로 갈라져 흐르는 불꽃 모양"""
    yy,xx=np.mgrid[:H,:W].astype(np.float32);u=(x-xx)/s;v=(yy-y)/s
    tail=np.clip(u,0,None);wob=.07*np.sin(u*5+f*1.9+np.sign(v)*1.3)*tail+.05*np.sin(u*11-f*2.7)*tail
    ed=np.sqrt(np.clip(u,0,None)*.52)*.92+wob;d=np.abs(v)/np.maximum(ed,.001)        # 1이면 충격파 바깥선
    inner=np.sqrt(np.clip(u-.50,0,None)*.52)*.74+wob*.5-.02;hole=np.clip((np.abs(v)-inner)*9,0,1)
    fade=np.clip((3.0+.5*np.sin(v*8+f*2.2)-u)/1.5,0,1);m=np.clip((1-d)*7,0,1)*(u>0)*hole*fade*al
    k=np.clip(1-(np.abs(v)-inner)/np.maximum(ed-inner,.01),0,1)*np.clip(1-u*.38,0,1)
    a0,a1,a2=np.float32([.20,.56,.95]),np.float32([.50,.90,1]),np.float32([1,1,.94]);t=np.clip(k*1.5+np.clip(.6-u,0,1),0,1)[...,None]
    col=np.where(t<.5,a0+(a1-a0)*t*2,a1+(a2-a1)*(t*2-1));g=cv2.GaussianBlur(m,(0,0),13)[...,None]
    c+=g*np.float32([.30,.70,1])*.75;m=cv2.GaussianBlur(m,(0,0),.8)[...,None];c[:]=c*(1-m)+col*m
def fr3(f):
    c=bg.copy();lift=0;X,rot,sx,sy,pose,al=PX,0,1,1,'idle',1;v=0
    t=f*.95;fl=np.sin(t)*(1 if np.cos(t)>0 else 1)
    if f<6:sy=1+.015*np.sin(f*.5)
    elif f<UP0:u=sm((f-6)/(UP0-6));sx,sy=1+.10*u,1-.15*u
    elif f<LEAN:u=f-UP0;pose='body';lift=(66+10*np.sin(u*.32))*ease(u/11);v=.95*fl;w=np.exp(-u*.35);sx,sy=1-.08*w,1+.12*w
    elif f<DASH:u=(f-LEAN)/(DASH-LEAN);pose='body';lift=66+12*np.sin((LEAN-UP0)*.32)*(1-u)*.8-4*u;X=PX-34*sm(u);rot=24*sm(u);v=.95*fl*(1-sm(u*1.8))-.75*sm(u);sx,sy=1-.05*sm(u),1
    elif f<RET:u=f-DASH;pose='body';lift=58;X=PX-34+22*u+13.5*u*u;rot=13;v=-.55+.6*ease(u/3);sx,sy=1.10,.80
    elif f<LAND:u=(f-RET)/(LAND-RET);pose='body';lift=330*(1-ease(u));X=PX-26*(1-sm(u));v=.85*fl*(1-.5*u);rot=-5*(1-u)
    else:u=f-LAND;w=np.exp(-u*.3)*np.cos(u*.8);sx,sy=1+.11*w,1-.12*w
    k=f-HIT;out=X>W+260
    # 그림자
    kn=sh=0
    if k>=0:kn=52*(ease(k/5) if k<5 else 1-sm((k-24)/22));sh=np.sin(k*2.2)*8*max(0,1-k/16)
    for x,r in [] if LY['on'] else ([] if out else [(X,72*(1-min(lift,300)/480))])+[(FX+kn,72)]:
        e=np.zeros((H,W),np.float32);cv2.ellipse(e,(int(x),G),(int(r),int(r*.18)),0,0,360,.35,-1);c*=1-cv2.GaussianBlur(e,(0,0),4)[...,None]
    if UP0<=f<LEAN and int(f)%8<8:  # 날갯짓 바람이 바닥에 인다
        puff(c,((f-UP0)%8)/8,PX,int((f-UP0)//8),5)
    if f>=LAND:puff(c,(f-LAND)/14,PX,31,8)
    # 섬광: 배경만 하얗게, 정령은 그대로 남는다
    if k>=-1 and not LY['on']:c+=(1-c)*float(np.interp(k,[-1,1,6,13],[.25,1,1,0]))
    fo=foe[:,::-1];fi=fo
    if 0<=k<7:w=.55*(1-k/7);fi=fo.copy();fi[...,:3]=fi[...,:3]*(1-w)+fi[...,3:]*np.float32([.75,.95,1])*w
    if not LY['on']:D(c,fi,FX+kn+sh,G-(26*np.sin(np.pi*cl(k/9)) if k>0 else 0),fo.shape[1]/2,fo.shape[0],s=175/foe.shape[0],rot=kn*.42)
    def hawk(x,a=1):
        if pose=='idle':D(BD(c),I,x,G,I.shape[1]/2,I.shape[0],s=Z4,sx=sx,sy=sy,rot=rot,al=a)
        else:im,p=flap(v);D(BD(c),im,x,G-lift-68,AX+p,AY+p,s=Z4,sx=sx,sy=sy,rot=rot,al=a)
    cy=G-lift-68
    if not out:
        if DASH<=f<RET:
            u=f-DASH
            for g in range(3):  # 지나온 길에 남는 넓고 옅은 바람결
                q=np.linspace(0,1,30);ln=min(X-PX+90,430-60*abs(g-1))
                if ln>30:band(c,np.stack([X-50-ln*q,cy-4+(g-1)*44*(1-.35*q)+7*np.sin(q*6+f*.9+g*2)],1),(15-4*abs(g-1))*(1-q)**.8+.1,.30,[.78,.95,1])
            for g in(2,1):hawk(X-44*g*cl(u/3),.22/g)
        if DASH<=f<RET:shell(c,X+142+4*np.sin(f*2),cy-4,112,cl((f-DASH+1)/3)*.96,f)
        hawk(X)
        if LEAN<=f<DASH:
            u=(f-LEAN)/(DASH-LEAN);bx,by=X+BK[0]+16*u,cy+BK[1]+14*u;o=np.zeros((H,W),np.float32);cv2.circle(o,(int(bx),int(by)),int(4+13*u),1,-1,cv2.LINE_AA);c+=cv2.GaussianBlur(o,(0,0),9)[...,None]*np.float32([.35,.8,1])*1.8*u+cv2.GaussianBlur(o,(0,0),2.5)[...,None]*u
            for j in range(7):  # 바람이 부리로 빨려든다
                q=(u*1.5+j/7)%1;an=j*.9+2.2;r0=120*(1-q);t=np.linspace(0,.32,10);r=r0+70*t;band(c,np.stack([bx+np.cos(an+t*1.6)*r,by+np.sin(an+t*1.6)*r*.8],1),3*np.sin(np.pi*(t/.32*.96+.02))+.1,.8*u*np.sin(np.pi*q),[.88,.99,1],[.40,.72,.92])
        if f>=DASH:
            if f<RET:shell(c,X+142+4*np.sin(f*2),cy-4,112,cl((f-DASH+1)/3)*.5,f)
    if 0<=k<18:  # 꿰뚫린 자리
        q=k/18
        for g,(tl,o) in enumerate(((-20,0),(22,2))):
            kk=cl((k-o)/13)
            if 0<kk<1:crescent(c,FX+70,G-88,128,1-kk,26*(1-kk)+1.5,tl,(.90,.99,1),66)
        burst(c,k/18,feat,6,12,190,.95)
    ring(c,(k-6)/14,BL);puff(c,(k-7)/20,FX,4,11)
    if LY['on']:return c
    if 0<=k<9:c=np.roll(c,int([10,-9,8,-6,5,-4,3,-2,0][k]),0)
    im=Image.fromarray((np.clip(c,0,1)*255).astype(np.uint8));d=ImageDraw.Draw(im);d.text((18,12),'질풍매 · 질풍 가르기',font=Ft,fill='#fff3c0',stroke_width=3,stroke_fill='#10251a');return np.array(im)
if __name__=='__main__':
    from multiprocessing import Pool
    with Pool(4) as q:R=q.map(fr3,range(N3),chunksize=4)
    ff=subprocess.Popen(['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r','30','-i','-','-c:v','libx264','-crf','17','-pix_fmt','yuv420p','-movflags','+faststart',S+'out/gale_rend.mp4'],stdin=subprocess.PIPE)
    for rep in(1,1,2):
        for x in R:
            for _ in range(rep):ff.stdin.write(x.tobytes())
    ff.stdin.close();ff.wait()
    fs=(12,18,21,24,28,40,48,52,54,56,57,58,59,60,61,62,65,69,73,86,91,96,101,110)
    Image.fromarray(np.vstack([np.hstack([cv2.resize(R[f],(560,235),interpolation=cv2.INTER_AREA) for f in fs[i:i+4]]) for i in range(0,24,4)])).save(S+'out/gale_sheet.png')
