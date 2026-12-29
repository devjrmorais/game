from PIL import Image
import numpy as np
from scipy import ndimage
a=np.array(Image.open("assets/folha_original.png").convert("RGBA"))
obj,n=ndimage.label(a[...,3]>40,np.ones((3,3)))
def linha(y0,y1,q):
    o=obj[y0:y1]; t=np.bincount(o.ravel(),minlength=n+1); t[0]=0
    grandes=sorted(np.argsort(t)[-q:], key=lambda c:np.nonzero(o==c)[1].mean())
    cx=[np.nonzero(o==c)[1].mean() for c in grandes]
    dono=np.zeros(n+1,int)-1
    for c in np.nonzero(t>8)[0]: dono[c]=int(np.argmin([abs(np.nonzero(o==c)[1].mean()-x) for x in cx]))
    out=[]
    for i,c in enumerate(grandes):
        b=a[y0:y1].copy(); b[...,3]=np.where((dono[o]==i)|((o==0)&ndimage.binary_dilation(dono[o]==i,iterations=2)),b[...,3],0)
        print(y0,i,"area",t[c],Image.fromarray(b[...,3]).getbbox())
        out.append(Image.fromarray(b).crop(Image.fromarray(b[...,3]).getbbox()))
    return out
corre=linha(130,330,8); avanco=linha(690,940,6)
# cada pixel vai para o corpo mais próximo (os arcos das espadas se tocam na folha)
g=a[345:650].copy()
nucleo=ndimage.binary_opening((g[...,3]>200)&(g[...,:3].mean(axis=2)<150),np.ones((9,9)))
r,k=ndimage.label(nucleo); t=np.bincount(r.ravel()); t[0]=0
ids=sorted(np.argsort(t)[-7:],key=lambda c:np.nonzero(r==c)[1].mean())
sem=np.where(np.isin(r,ids),r,0)
_,ind=ndimage.distance_transform_edt(sem==0,return_indices=True)
dono=sem[ind[0],ind[1]]
golpe=[]
for c in ids:
    f=g.copy(); f[...,3]=np.where(dono==c,f[...,3],0)
    o,q=ndimage.label(f[...,3]>20); tam=np.bincount(o.ravel()); f[...,3]=np.where(tam[o]>700,f[...,3],0)
    im=Image.fromarray(f); golpe.append(im.crop(im.getchannel("A").point(lambda v:255 if v>20 else 0).getbbox()))
K=0.85
def quadro(f,dy=0):
    f=f.resize((round(f.width*K),round(f.height*K)),Image.LANCZOS)
    m=np.array(f)[...,3]>0; pes=np.nonzero(m[int(f.height*.85):])[1]
    cx=(pes.min()+pes.max())//2 if len(pes) else f.width//2
    q=Image.new("RGBA",(320,256)); q.paste(f,(160-int(cx),236-f.height+dy),f); return q
p=avanco[5]
anims=[[quadro(p,d) for d in (0,-1,-2,-1)],[quadro(f) for f in corre],[quadro(avanco[2]),quadro(avanco[3])],
 [quadro(f) for f in golpe[1:6]],[quadro(golpe[0])]*2,[quadro(f) for f in avanco[:5]]]
folha=Image.new("RGBA",(320*8,256*6))
for l,qs in enumerate(anims):
    for i,q in enumerate(qs): folha.paste(q,(i*320,l*256))
folha.save("assets/heroi.png")

# corrida: tronco fixo (sem tremor) e pernas articuladas recortadas da própria folha
import math
from PIL import ImageDraw, ImageEnhance
S=Image.fromarray(a)
def peca(x0,y0,pts,pivo):
    m=Image.new("L",S.size); ImageDraw.Draw(m).polygon([(x0+x,y0+y) for x,y in pts],fill=255)
    p=Image.new("RGBA",S.size); p.paste(S,(0,0),m)
    px,py=x0+pivo[0],y0+pivo[1]
    return p.crop((px-70,py-70,px+70,py+70))
coxa=peca(750,140,[(80,88),(104,88),(113,104),(112,116),(96,116),(83,103)],(91,93))
canela=peca(750,140,[(93,106),(112,106),(114,129),(125,140),(123,159),(96,161),(88,140),(93,124)],(103,110))
T0=math.degrees(math.atan2(12,17)); C0=math.degrees(math.atan2(3,35))
tronco=S.crop((0,140,150,320))
m=Image.new("L",tronco.size,255)
ImageDraw.Draw(m).polygon([(46,100),(66,101),(105,93),(124,85),(150,85),(150,180),(0,180),(0,118),(46,114)],fill=0)
t=Image.new("RGBA",tronco.size); t.paste(tronco,(0,0),m)
b=np.array(t); o,_=ndimage.label(b[...,3]>40,np.ones((3,3))); tam=np.bincount(o.ravel()); tam[0]=0
b[...,3]=np.where(ndimage.binary_dilation(o==tam.argmax(),iterations=2),b[...,3],0); t=Image.fromarray(b)
def perna(q,hx,hy,fase,escuro):
    w=fase*math.tau
    th=40*math.sin(w)+8
    ca=th-(12+75*max(0,math.cos(w)))
    L=23
    jx,jy=hx+L*math.sin(math.radians(th)),hy+L*math.cos(math.radians(th))
    for img,ang,x,y in ((canela,ca-C0,jx,jy),(coxa,th-T0,hx,hy)):
        r=img.rotate(ang,Image.BICUBIC,center=(70,70))
        if escuro:
            al=r.getchannel("A"); r=ImageEnhance.Brightness(r).enhance(.62); r.putalpha(al)
        q.alpha_composite(r,(round(x)-70,round(y)-70))
def corrida(i,n=12):
    f=i/n
    q=Image.new("RGBA",(220,230))
    perna(q,104,115,f+.5,True)
    perna(q,100,117,f,False)
    q.alpha_composite(t,(30,22))
    base=q.getbbox()[3]
    q=q.resize((round(220*K),round(230*K)),Image.LANCZOS)
    voo=round(abs(math.sin(f*math.tau))*5)
    out=Image.new("RGBA",(320,256))
    out.paste(q,(160-round(100*K),236-round(base*K)-voo),q)
    return out

# guardar as espadas: braços articulados + espadas que vão da mão até as costas
idle=anims[0][0]
def recorte(img,pts):
    m=Image.new("L",img.size); ImageDraw.Draw(m).polygon(pts,fill=255)
    p=Image.new("RGBA",img.size); p.paste(img,(0,0),m); return p,m
bracoE=[(131,140),(141,143),(139,155),(134,168),(134,174),(117,176),(117,163),(123,159),(126,148)]
bracoD=[(176,140),(188,141),(194,155),(198,165),(204,171),(188,177),(183,168),(179,155),(175,148)]
limpa=idle.copy(); m=Image.new("L",idle.size); d=ImageDraw.Draw(m)
d.line([(126,173),(100,217)],fill=255,width=13); d.line([(195,173),(220,219)],fill=255,width=13)
limpa.paste((0,0,0,0),(0,0),m)
corpo=limpa.copy(); bracos=[]
for pts,sh,el,mao,corte in ((bracoE,(137,142),(130,154),(125,169),[(100,154),(160,154),(160,200),(100,200)]),
                        (bracoD,(181,143),(188,154),(193,169),[(160,154),(220,154),(220,200),(160,200)])):
    p,mk=recorte(limpa,pts); corpo.paste((0,0,0,0),(0,0),mk)
    ante,mc=recorte(p,corte); sup=p.copy(); sup.paste((0,0,0,0),(0,0),mc)
    bracos.append((sup,ante,sh,el,mao))
def ang(a,b): return math.degrees(math.atan2(b[1]-a[1],b[0]-a[0]))
def gira(img,c,graus,destino):
    r=img.rotate(-graus,Image.BICUBIC,center=c,translate=(destino[0]-c[0],destino[1]-c[1])); return r
def espada(q,cabo,graus):
    E=4; c=Image.new("RGBA",(320*E,256*E)); d=ImageDraw.Draw(c)
    ux,uy=math.cos(math.radians(graus)),math.sin(math.radians(graus)); l=78
    P=lambda s,o=0:((cabo[0]+ux*s-uy*o)*E,(cabo[1]+uy*s+ux*o)*E)
    d.line([P(0),P(17)],fill=(60,35,25),width=5*E)
    d.polygon([P(17,-3),P(l-9,-3),P(l),P(l-9,3),P(17,3)],fill=(190,196,206),outline=(45,45,60),width=E)
    d.line([P(17,-8),P(17,8)],fill=(190,142,56),width=4*E)
    for s,cor in ((0,(190,142,56)),(17,(165,28,36))):
        x,y=P(s); d.ellipse([x-3*E,y-3*E,x+3*E,y+3*E],fill=cor)
    q.alpha_composite(c.resize((320,256),Image.LANCZOS))
# (tempo, x da mão, y da mão, ângulo da espada) para o braço esquerdo; o direito é espelhado
CHAVES=[(0,125,169,117),(.18,109,151,180),(.36,108,128,250),(.52,115,113,335),(.66,117,116,405),(.82,116,146,405),(1,125,169,405)]
def pose(t):
    for k0,k1 in zip(CHAVES,CHAVES[1:]):
        if t<=k1[0]:
            f=(t-k0[0])/(k1[0]-k0[0]); return [p+(q-p)*f for p,q in zip(k0[1:],k1[1:])]
    return CHAVES[-1][1:]
def quadro_guardar(t):
    hx,hy,g=pose(t)
    atras=Image.new("RGBA",(320,256)); frente=atras.copy(); braco=atras.copy()
    for lado,(sup,ante,sh,el,mao) in enumerate(bracos):
        alvo=(hx,hy) if lado==0 else (318-hx,hy)
        L1,L2=math.dist(sh,el),math.dist(el,mao)
        dist=math.dist(sh,alvo); esc=max(1,dist/(L1+L2-.1))
        a1,a2=L1*esc,L2*esc; dist=max(min(dist,a1+a2-.01),abs(a1-a2)+.01)
        base=math.atan2(alvo[1]-sh[1],alvo[0]-sh[0])
        ab=math.acos((a1*a1+dist*dist-a2*a2)/(2*a1*dist))
        th=base+(ab if lado==0 else -ab)
        cot=(sh[0]+a1*math.cos(th),sh[1]+a1*math.sin(th))
        braco.alpha_composite(gira(sup,sh,ang(sh,cot)-ang(sh,el),sh))
        braco.alpha_composite(gira(ante,el,ang(cot,alvo)-ang(el,mao),(round(cot[0]),round(cot[1]))))
        guardada=t>=.66
        sa=g if lado==0 else 180-g
        ux,uy=math.cos(math.radians(sa)),math.sin(math.radians(sa))
        cabo=((108,108) if lado==0 else (210,108)) if guardada else (alvo[0]-ux*10,alvo[1]-uy*10)
        espada(atras if g>300 else frente,cabo,sa)
    q=atras; q.alpha_composite(corpo); q.alpha_composite(frente); q.alpha_composite(braco); return q

def respira(f,i,n=8):
    k=1+.014*math.sin(i/n*math.tau); c=f.crop((0,0,320,238)).resize((320,round(238*k)),Image.BICUBIC)
    q=Image.new("RGBA",(320,256)); q.paste(c,(0,238-c.height)); q.alpha_composite(f.crop((0,238,320,256)),(0,238)); return q
def no_chao(f):
    b=np.array(f); y=np.nonzero(((b[...,3]>150)&(b[...,:3].mean(axis=2)<130)).any(axis=1))[0].max()
    q=Image.new("RGBA",(320,256)); q.paste(f,(0,238-int(y))); return q

linhas=[[respira(no_chao(idle),i) for i in range(8)],[no_chao(corrida(i)) for i in range(12)]]
linhas+=[[no_chao(f) for f in anims[k]] for k in (2,3,4,5)]
linhas[2]=anims[2]
fim=no_chao(quadro_guardar(1))
linhas+=[[respira(fim,i) for i in range(8)],[no_chao(quadro_guardar(i/13)) for i in range(14)]]
nova=Image.new("RGBA",(320*14,256*len(linhas)))
for l,qs in enumerate(linhas):
    for i,f in enumerate(qs): nova.paste(f,(i*320,l*256))
nova.save("assets/heroi.png")
