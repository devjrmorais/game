from PIL import Image
import numpy as np
from scipy import ndimage
def fatia(folha,faixas,qtd):
    a=np.array(Image.open(folha).convert("RGBA")); saida=[]
    for (y0,y1),n in zip(faixas,qtd):
        g=a[y0:y1].copy()
        r,_=ndimage.label(ndimage.binary_opening((g[...,3]>200)&(g[...,:3].mean(axis=2)<170),np.ones((5,5))))
        t=np.bincount(r.ravel()); t[0]=0
        ids=sorted(np.argsort(t)[-n:],key=lambda c:np.nonzero(r==c)[1].mean())
        sem=np.where(np.isin(r,ids),r,0)
        _,ind=ndimage.distance_transform_edt(sem==0,return_indices=True); dono=sem[ind[0],ind[1]]
        qs=[]
        for c in ids:
            f=g.copy(); f[...,3]=np.where(dono==c,f[...,3],0)
            im=Image.fromarray(f); qs.append(im.crop(im.getchannel("A").point(lambda v:255 if v>60 else 0).getbbox()))
        saida.append(qs)
    return saida
def monta(nome,linhas,k):
    s=Image.new("RGBA",(320*8,220*len(linhas)))
    for l,qs in enumerate(linhas):
        for i,f in enumerate(qs):
            f=f.resize((round(f.width*k),round(f.height*k)),Image.LANCZOS)
            s.paste(f,(i*320+160-f.width//2,l*220+212-f.height))
    s.save("assets/%s.png"%nome)
    print(nome,[max(f.height*k for f in q) for q in linhas])
# linhas finais: parado, mover, atacar, dano, morrer
p,m,at,d=fatia("assets/folha_gargula.png",[(0,218),(226,390),(395,612),(618,845)],[5,8,7,6])
def sem_poeira(f):
    b=np.array(f); b[...,3]=np.where(b[...,:3].mean(axis=2)>185,0,b[...,3]); return Image.fromarray(b)
voo=[sem_poeira(at[3]),sem_poeira(at[2])]
monta("gargula",[p,voo,[at[1],at[2],at[2]],[d[2]],[d[3],d[4],d[5]]],.7)
p,m,at,d=fatia("assets/folha_lagarto.png",[(40,250),(285,405),(440,615),(635,825)],[6,8,7,6])
m=[f.resize((round(f.width*1.35),round(f.height*1.35)),Image.LANCZOS) for f in m]
monta("lagarto",[p,m,[at[0],at[2],at[2]],[d[0]],[d[3],d[5]]],.72)
