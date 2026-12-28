"""두 정령을 위아래로 세운 시작 그림. 실행: python3 bell_frame.py <출력 png> <위 정령 0~2> <아래 정령 0~2>  (0 방울링, 1 초롱령, 2 백화선령)"""
import cv2,numpy as np,sys,os
# 영상 한 칸(1112x412) = 전투 창 전체(660x208)가 되도록 정령을 놓는다. 게임 1px = p
P=os.path.dirname(os.path.abspath(__file__))+'/../../../../art/spirit_sheets/cutout/grass_bellflower_%d.webp';T=[62,66,76];HOV=[0,8,12];FX=[100,117,129];p=1112/660;W,H=1112,834;AX=166;MT=(412-208*p)/2
o=np.zeros((H,W,3),np.float32);o[:]=(255,0,255);o[412:422]=(60,20,40)
for r,i in enumerate(map(int,sys.argv[2:4])):
    a=cv2.imread(P%i,-1).astype(np.float32);s=.96*T[i]*2.2/float((a[...,3]>100).sum())**.5*p/2.2;q=cv2.resize(a,None,fx=s,fy=s,interpolation=cv2.INTER_AREA);ys,xs=np.where(q[...,3]>60);q=q[ys.min():ys.max()+1,xs.min():xs.max()+1];h,w=q.shape[:2]
    y1=int((0,422)[r]+MT+(121+55)*p-HOV[i]*p*.5);x0=int(AX*p-FX[i]*p/2.2*.96);A=q[...,3:]/255;R=o[y1-h:y1,x0:x0+w];R[:]=q[...,:3]*A+R*(1-A);print(i,x0,y1,w,h)
cv2.imwrite(sys.argv[1],o.astype(np.uint8));print('1px=',p,'창 위',MT,'상대 x',(AX+328)*p)
