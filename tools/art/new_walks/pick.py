import numpy as np,cv2,json,sys
S=__import__('os').environ['WALK_TMP']+'/walkin/'
def small(nm,r):
    K=np.load(S+nm+'.npy',mmap_mode='r');c=json.load(open(S+nm+'.cuts.json'));o=[]
    for k in K:
        f=np.array(k[:,c[r]:c[r+1]]).astype(np.float32);n,l,s,_=cv2.connectedComponentsWithStats((f[...,3]>40).astype(np.uint8));b=l==1+np.argmax(s[1:,4])
        f[...,3]*=b;f[...,:3]*=f[...,3:]/255;o.append(cv2.resize(f,None,fx=.25,fy=.25,interpolation=cv2.INTER_AREA))
    return np.array(o)
def pick(nm,r,lo=14,hi=40):
    X=small(nm,r);ys=np.nonzero((X[...,3]>60).any((0,2)))[0];cut=int(ys[0]+.68*(ys[-1]-ys[0]))
    def D(Y):
        T=Y.reshape(len(Y),-1);G=T@T.T;q=np.diag(G);return np.sqrt(np.maximum(q[:,None]+q[None]-2*G,0))
    A=D(X);B=D(X[:,cut:]);R=[];n=len(X);na,nb=np.percentile(A,80),np.percentile(B,80)
    for p in range(lo,hi):
        for s in range(6,n-p):
            k=[s+round(p*i/8) for i in range(9)];st=[A[k[i],k[i+1]]/na+B[k[i],k[i+1]]/nb for i in range(8)]
            seam=A[s,s+p]/na+B[s,s+p]/nb
            v=abs(A[s+1-2,s+p-1]/na+B[s-1,s+p-1]/nb)
            R.append((seam+.5*v+.25*np.std(st)/np.mean(st),round(float(seam),2),s,p,round(float(np.std(st)/np.mean(st)),2)))
    R.sort();out=[];
    for q in R:
        if all(abs(q[3]-o[3])>2 for o in out):out.append(q)
        if len(out)==4:break
    return out
if __name__=='__main__':
    for nm in sys.argv[1:]:
        for r in range(3):print(nm,r,' '.join(f'({q[2]},{q[3]}) {q[1]}/{q[4]}' for q in pick(nm,r)),flush=True)
