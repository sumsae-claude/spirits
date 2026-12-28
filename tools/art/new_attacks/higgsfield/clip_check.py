"""게임에 넣은 칸별 규격(sized) 기술 전부에서, 효과가 전투 창 끝이나 시트 끝에 또렷하게 걸려 잘려 보이는지 잰다.
실행(저장소 맨 위에서): python3 tools/art/new_attacks/higgsfield/clip_check.py   (몇 초)"""
import json,cv2,os
from concurrent.futures import ThreadPoolExecutor
P=json.load(open('data/spirit_previews.json'));Z=json.load(open('data/spirit_sizes.json'));D=json.load(open('data/spirits.json'));D=D.get('spirits',D);K=json.load(open('data/skills.json'));K=K.get('skills',K)
def one(t):
    i,k=t;c=P[i]['casts'][k];g=c.get('effect');m=Z[i]['casts'][k].get('fx');p=f'assets/spirit_previews/{i}/{k}_vfx.webp'
    if not g or not m or not os.path.exists(p):return t,None
    if isinstance(m,dict):return t,'dict'
    a=cv2.imread(p,-1)[...,3]/255.;W,H=g['frame_width'],g['frame_height'];o={}
    for n in range(g['frames']):
        q=a[n//5*H:n//5*H+H,n%5*W:n%5*W+W];x0,y0,s=m[min(n,len(m)-1)][:3]
        for w,v,b in(('위',-120,0),('아래',86,0),('왼쪽',-165,1),('오른쪽',493,1)):
            j=round((v-(x0 if b else y0))/s)
            if 0<=j<(W if b else H):
                u=int(((q[:,j] if b else q[j])>.35).sum()*s)
                if u>4:o.setdefault(w,[]).append(u)
        for w,e in(('시트위',q[1]),('시트아래',q[-2]),('시트왼',q[:,1]),('시트오른',q[:,-2])):
            u=int((e>.5).sum()*s)
            if u>8:o.setdefault(w,[]).append(u)
    return t,{w:f'{len(v)}/{g["frames"]}칸 최대 {max(v)}' for w,v in o.items()}
L=[(i,k) for i,v in P.items() for k,c in(v.get('casts') or {}).items() if c.get('sized')]
with ThreadPoolExecutor(4) as x:
    for (i,k),r in x.map(one,L):print(D[i]['name'],K[k]['name'] if k in K else k,i,k,r or ('없음' if r=={} else r))
