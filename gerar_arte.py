from PIL import Image
c=Image.open("assets/cenario_original.png").convert("RGB")
c.resize((1280,1100),Image.LANCZOS).crop((0,40,1280,1000)).save("assets/fundo.png")
