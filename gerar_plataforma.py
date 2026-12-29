# chão flutuante original: rocha escura com veios de brasa e capim seco
from PIL import Image, ImageDraw, ImageFilter
import random, math
E=4
def chao(larg,semente):
    random.seed(semente); W,H=larg+20,104
    P=lambda pts:[(x*E,y*E) for x,y in pts]
    im=Image.new("RGBA",(W*E,H*E)); d=ImageDraw.Draw(im)
    base=[(10,16),(W-10,16),(W-14,34)]
    n=9
    for i in range(1,n):
        x=W-14-(W-28)*i/n
        fundo=38+52*math.sin(math.pi*i/n)**.7+random.randint(-9,9)
        base.append((x,fundo))
    base.append((14,34))
    d.polygon(P(base),fill=(66,26,24),outline=(26,8,8),width=3*E)
    mascara=im.getchannel("A")
    pedras=Image.new("RGBA",im.size); p=ImageDraw.Draw(pedras)
    for _ in range(larg//5):
        x,y=random.uniform(10,W-10),random.uniform(24,92); r=random.uniform(6,14)
        cor=random.choice([(104,36,28),(84,28,24),(130,46,30),(54,20,20)])
        pts=[(x+math.cos(a)*r*random.uniform(.7,1.3),y+math.sin(a)*r*.7*random.uniform(.7,1.3)) for a in [k*math.tau/6 for k in range(6)]]
        p.polygon(P(pts),fill=cor,outline=(30,8,8),width=E)
    for _ in range(4):
        x,y=random.uniform(30,W-30),random.uniform(32,52); pts=[(x,y)]
        for _ in range(4):
            x+=random.uniform(-9,9); y+=random.uniform(4,10); pts.append((x,y))
        p.line(P(pts),fill=(255,184,48),width=2*E,joint="curve")
    pedras.putalpha(Image.composite(pedras.getchannel("A"),Image.new("L",im.size),mascara))
    im.alpha_composite(pedras); d=ImageDraw.Draw(im)
    d.rounded_rectangle(P([(4,12),(W-4,28)]),radius=8*E,fill=(184,40,20),outline=(46,8,4),width=2*E)
    d.rounded_rectangle(P([(7,13),(W-7,19)]),radius=3*E,fill=(255,120,36))
    for x in range(10,W-8,4):
        h=random.uniform(3,10); dx=random.uniform(-4,4)
        d.polygon(P([(x-2,16),(x+dx,16-h),(x+2,16)]),fill=random.choice([(255,92,28),(214,44,20),(255,176,60)]))
    return im.resize((W,H),Image.LANCZOS)
for i,w in enumerate((140,160,180,200,240,300)): chao(w,i+3).save("assets/chao_%d.png"%w)
