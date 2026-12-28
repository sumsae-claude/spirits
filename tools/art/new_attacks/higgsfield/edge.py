"""새로 찍은 영상에서 그림이 화면 끝에 닿아 잘린 칸을 센다. 게임에 넣기 전에 먼저 잰다.
실행: python3 edge.py <영상.mp4> [줄 수, 기본 2]"""
import sys,cv2,numpy as np
c=cv2.VideoCapture(sys.argv[1]);R=int(sys.argv[2]) if len(sys.argv)>2 else 2;A=[]
while True:
    k,f=c.read()
    if not k:break
    A.append(f.astype(np.int16))
H=A[0].shape[0]//R
for r in range(R):
    y0,y1=r*H+(8 if r else 0),(r+1)*H-(8 if r<R-1 else 0);bg=np.median(A[0][y0+2:y0+12].reshape(-1,3),0);o={}      # 칸 사이 막대(위아래 8px)는 뺀다
    for n,f in enumerate(A):
        q=np.abs(f[y0:y1]-bg).max(-1)>70
        for k,e in(('왼쪽',q[:,2]),('오른쪽',q[:,-3]),('위',q[3]),('아래',q[-6])):
            if e.sum()>6:o.setdefault(k,[]).append((n,int(e.sum())))
    print(f'{r+1}번째 줄',{k:f'{len(v)}칸({v[0][0]}~{v[-1][0]}), 최대 {max(x[1] for x in v)}px' for k,v in o.items()} or '잘린 곳 없음')
