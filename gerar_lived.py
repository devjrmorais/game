"""Gera assets/lived.png (320x256 por celula) e assets/retrato_lived.png (512x512).
Usa apenas PIL e numpy.
"""
import math
from PIL import Image, ImageDraw
import numpy as np

CELL_W, CELL_H = 320, 256
FOOT_Y = 238
SCALE = 1.12  # iguala altura visual (~161 px) com heroi.png e dragao.png


def label_components(mask: np.ndarray):
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    cur = 0
    sizes = [0]
    for y in range(h):
        for x in range(w):
            if mask[y, x] and labels[y, x] == 0:
                cur += 1
                stack = [(y, x)]
                labels[y, x] = cur
                cnt = 0
                while stack:
                    cy, cx = stack.pop()
                    cnt += 1
                    for dy in (-1, 0, 1):
                        ny = cy + dy
                        if ny < 0 or ny >= h:
                            continue
                        for dx in (-1, 0, 1):
                            nx = cx + dx
                            if 0 <= nx < w and mask[ny, nx] and labels[ny, nx] == 0:
                                labels[ny, nx] = cur
                                stack.append((ny, nx))
                sizes.append(cnt)
    return labels, np.array(sizes)


def keep_largest(arr_rgba: np.ndarray, min_area: int = 80, largest_only: bool = True) -> Image.Image:
    mask = arr_rgba[..., 3] > 20
    labels, sizes = label_components(mask)
    if len(sizes) <= 1:
        return Image.fromarray(arr_rgba)
    out = arr_rgba.copy()
    if largest_only:
        best = int(np.argmax(sizes[1:]) + 1)
        out[labels != best, 3] = 0
    else:
        keep = sizes >= min_area
        keep[0] = False
        keep[int(np.argmax(sizes[1:]) + 1)] = True
        out[~keep[labels], 3] = 0
    return Image.fromarray(out)


def crop_poly(src: np.ndarray, y0: int, y1: int, pts: list, largest_only: bool = True, min_area: int = 80) -> Image.Image:
    h = y1 - y0
    w = src.shape[1]
    pm = Image.new("L", (w, h), 0)
    ImageDraw.Draw(pm).polygon([(x, y - y0) for x, y in pts], fill=255)
    sub = src[y0:y1].copy()
    sub[np.array(pm) <= 128, 3] = 0
    im = keep_largest(sub, min_area=min_area, largest_only=largest_only)
    bbox = im.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()
    return im.crop(bbox) if bbox else im


def crop_band(src: np.ndarray, y0: int, y1: int, x0: int, x1: int, largest_only: bool = True, min_area: int = 80) -> Image.Image:
    return crop_poly(src, y0, y1, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], largest_only=largest_only, min_area=min_area)


def to_cell(frame: Image.Image, scale: float = SCALE, dy: int = 0) -> Image.Image:
    nw = max(1, round(frame.width * scale))
    nh = max(1, round(frame.height * scale))
    # limita altura maxima para nao vazar da celula (ex.: golpe overhead gigante)
    if nh > CELL_H - 12:
        k = (CELL_H - 12) / nh
        nw = max(1, round(nw * k))
        nh = CELL_H - 12
    f = frame.resize((nw, nh), Image.LANCZOS)
    arr = np.array(f)
    body = (arr[..., 3] > 170) & (arr[..., :3].mean(axis=2) < 180)
    foot_band = body[int(nh * 0.72):]
    if foot_band.any():
        xs = np.nonzero(foot_band)[1]
        cx = (int(xs.min()) + int(xs.max())) // 2
    elif body.any():
        xs = np.nonzero(body)[1]
        cx = int(xs.mean())
    else:
        cx = nw // 2
    ys = np.nonzero(arr[..., 3] > 120)[0]
    bot = int(ys.max()) if len(ys) else nh
    q = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    px = max(0, min(CELL_W - nw, CELL_W // 2 - cx))
    py = max(0, min(CELL_H - nh, FOOT_Y - bot + dy))
    q.paste(f, (px, py), f)
    return q


def respira(f: Image.Image, i: int, n: int = 8) -> Image.Image:
    k = 1.0 + 0.018 * math.sin(i / n * math.tau)
    c = f.crop((0, 0, CELL_W, FOOT_Y)).resize((CELL_W, round(FOOT_Y * k)), Image.BICUBIC)
    q = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    q.paste(c, (0, FOOT_Y - c.height))
    q.alpha_composite(f.crop((0, FOOT_Y, CELL_W, CELL_H)), (0, FOOT_Y))
    return q


def build_lived_sheet():
    src = np.array(Image.open("assets/folha_lived.png").convert("RGBA"))

    # Row 0: correr (8 quadros)
    r0_cuts = [0, 134, 257, 386, 510, 643, 762, 878, 1024]
    correr = [crop_band(src, 128, 288, r0_cuts[i], r0_cuts[i + 1], largest_only=True) for i in range(8)]

    # Row 1: atacar (0..6) + parado (7)
    r1_y0, r1_y1 = 348, 608
    r1_polys = [
        [(0, r1_y0), (145, r1_y0), (145, 480), (124, 540), (124, r1_y1), (0, r1_y1)],
        [(145, r1_y0), (255, r1_y0), (255, r1_y1), (124, r1_y1), (124, 540), (145, 480)],
        [(255, r1_y0), (386, r1_y0), (386, r1_y1), (255, r1_y1)],
        [(386, r1_y0), (513, r1_y0), (513, r1_y1), (386, r1_y1)],
        [(513, r1_y0), (636, r1_y0), (636, 488), (618, 550), (636, r1_y1), (513, r1_y1)],
        # Quadro 5 tem ponta de energia avancando para direita
        [(636, r1_y0), (732, r1_y0), (732, 462), (796, 496), (732, 542), (732, r1_y1), (636, r1_y1), (618, 550), (636, 488)],
        [(732, r1_y0), (898, r1_y0), (898, r1_y1), (732, r1_y1), (732, 542), (796, 496), (732, 462)],
        [(898, r1_y0), (1024, r1_y0), (1024, r1_y1), (898, r1_y1)],
    ]
    row1 = [crop_poly(src, r1_y0, r1_y1, poly, largest_only=True) for poly in r1_polys]
    atacar = row1[:7]
    idle_base = to_cell(row1[7], scale=1.06)

    # Row 2: salto com asas / mergulho / aterrissagem (8 quadros limpos)
    r2_y0, r2_y1 = 652, 926
    r2_cuts = [0, 118, 226, 344, 456, 636, 758, 912, 1024]
    voo = [crop_band(src, r2_y0, r2_y1, r2_cuts[i], r2_cuts[i + 1], largest_only=True) for i in range(8)]

    linhas = [
        [respira(idle_base, i) for i in range(8)],                                           # 0: parado (8)
        [to_cell(f, scale=1.10) for f in correr],                                            # 1: correr (8)
        [to_cell(voo[2], scale=1.00, dy=-6), to_cell(voo[3], scale=0.98, dy=-10), to_cell(voo[4], scale=0.92, dy=-12)],  # 2: pular (3 - 3o quadro = asas abertas no pulo duplo!)
        [to_cell(f, scale=0.96) for f in atacar],                                            # 3: atacar (7)
        [to_cell(voo[7], scale=1.04), idle_base],                                            # 4: dano (2)
        [to_cell(voo[0], scale=1.05), to_cell(voo[5], scale=1.00, dy=-6), to_cell(voo[6], scale=0.94, dy=-4), to_cell(voo[7], scale=1.04)],  # 5: investida (4)
    ]

    max_cols = max(len(r) for r in linhas)
    sheet = Image.new("RGBA", (CELL_W * max_cols, CELL_H * len(linhas)), (0, 0, 0, 0))
    for r_idx, row in enumerate(linhas):
        for c_idx, cell in enumerate(row):
            sheet.paste(cell, (c_idx * CELL_W, r_idx * CELL_H))
    sheet.save("assets/lived.png")
    print("Saved assets/lived.png", sheet.size, "rows:", [len(r) for r in linhas])

    pw, ph = 140, 112
    prev = Image.new("RGBA", (pw * max_cols, ph * len(linhas)), (24, 20, 36, 255))
    pd = ImageDraw.Draw(prev)
    for r_idx, row in enumerate(linhas):
        for c_idx, cell in enumerate(row):
            sm = cell.resize((pw, ph), Image.LANCZOS)
            prev.alpha_composite(sm, (c_idx * pw, r_idx * ph))
            pd.rectangle([c_idx * pw, r_idx * ph, (c_idx + 1) * pw - 1, (r_idx + 1) * ph - 1], outline=(70, 60, 100, 150))
    prev.convert("RGB").save(r"C:\Users\sagal\.gemini\antigravity\brain\9b4191a0-4797-4aa2-a276-3915565f51d8\scratch\lived_preview.png")


def build_lived_portrait():
    raw = Image.open("assets/retrato_lived_orig.jpg").convert("RGB")
    # Enquadra bem o personagem + foice
    crop = raw.crop((20, 40, 990, 1010)).resize((512, 512), Image.LANCZOS)
    arr = np.array(crop, dtype=np.float32)

    # Fundo gradiente escuro magenta/ciano que se funde perfeitamente com o preto da imagem
    yy, xx = np.mgrid[0:512, 0:512]
    g_m = np.clip(1.0 - np.sqrt((xx - 295) ** 2 + (yy - 210) ** 2) / 290.0, 0.0, 1.0) ** 2.0
    g_c = np.clip(1.0 - np.sqrt((xx - 135) ** 2 + (yy - 340) ** 2) / 260.0, 0.0, 1.0) ** 2.2
    bg = np.zeros((512, 512, 3), dtype=np.float32)
    bg[..., 0] = 16 + g_m * 115 + g_c * 14
    bg[..., 1] = 10 + g_m * 22 + g_c * 78
    bg[..., 2] = 24 + g_m * 68 + g_c * 135

    lum = arr.max(axis=2)
    alpha = np.clip((lum - 8.0) / 18.0, 0.0, 1.0)
    comp = bg * (1.0 - alpha[..., None]) + arr * alpha[..., None]
    Image.fromarray(np.clip(comp, 0, 255).astype(np.uint8)).save("assets/retrato_lived.png")
    print("Saved assets/retrato_lived.png (512, 512)")


if __name__ == "__main__":
    build_lived_sheet()
    build_lived_portrait()
