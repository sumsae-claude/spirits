"""두 줄 시작 그림(계열 공통): kframe.py <출력> <시트 이름, 예 grass_dandelion> <위 단계> <아래 단계> <크기 셋> <뜬 높이 셋>"""
import cv2,numpy as np,sys,os
o_,fam,u,d,T,HV=sys.argv[1:7];T=[float(v) for v in T.split(',')];HV=[float(v) for v in HV.split(',')];p=1112/660;W,H=1112,834;AX=166;MT=(412-208*p)/2
o=np.zeros((H,W,3),np.float32);o[:]=(255,0,255);o[412:422]=(60,20,40)
for r,i in enumerate((int(u),int(d))):
    a=cv2.imread(os.path.dirname(os.path.abspath(__file__))+f'/../../../../art/spirit_sheets/cutout/{fam}_{i}.webp',-1).astype(np.float32);s=.96*T[i]*p/float((a[...,3]>100).sum())**.5;q=cv2.resize(a,None,fx=s,fy=s,interpolation=cv2.INTER_AREA);ys,xs=np.where(q[...,3]>60);q=q[ys.min():ys.max()+1,xs.min():xs.max()+1];h,w=q.shape[:2]
    if len(sys.argv)>7:                       # 반투명한 솜털·빛: 배경색이 비치지 않게 크림색으로 채운다
        A=q[...,3:]/255;c=np.float32([226,244,250]);q[...,:3]=np.where(A>.9,q[...,:3],q[...,:3]*A+c*(1-A));q[...,3:]=np.clip((A-float(sys.argv[7]))/.12,0,1)*255
    m=q[...,3]>100;ft=np.where(m[int(h*.86):].any(0))[0];fx=(ft.min()+ft.max())/2;bx=float((m*np.arange(w)).sum()/m.sum());fx=.5*fx+.5*bx;y1=int((0,422)[r]+MT+(121+55)*p-HV[i]*p*.5);x0=int(AX*p-fx);A=q[...,3:]/255;R=o[y1-h:y1,x0:x0+w];R[:]=q[...,:3]*A+R*(1-A);print(i,'왼쪽',x0,'위',y1-h-(0,422)[r],'크기',w,h)
cv2.imwrite(o_,o.astype(np.uint8))
