from collections import deque
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(BASE_DIR, "assets")
os.makedirs(ASSETS, exist_ok=True)

ART_DIR = r"C:\Users\sagal\.gemini\antigravity\brain\9b4191a0-4797-4aa2-a276-3915565f51d8"
REI_SHEET = os.path.join(ART_DIR, "rei_saga_idle_sheet_1798572902075.jpg")
RAINHA_SHEET = os.path.join(ART_DIR, "rainha_krishina_sprite_sheet_1798572896558.jpg")
TOWN_NPCS = os.path.join(ART_DIR, "town_npcs_sheet_1798572850302.jpg")
AURORA_PORTRAIT = os.path.join(ART_DIR, "aurora_cleric_portrait_1798572832845.jpg")
AURORA_BACK = os.path.join(ART_DIR, "aurora_cleric_back_walk_sheet_1798572830059.jpg")


def remove_magenta_bg(rgb: np.ndarray) -> np.ndarray:
    """Clean #FF00FF chroma key removal with slight edge despill (preserves reds, pinks, golds & whites)."""
    f = rgb.astype(np.float32)
    r, g, b = f[:, :, 0], f[:, :, 1], f[:, :, 2]
    # Pure magenta has VERY high R & B and VERY low G
    magenta_score = np.minimum(r, b) - g
    is_bg = (magenta_score > 95.0) & (r > 130.0) & (b > 130.0) & (g < 140.0)
    # Soft fringe removal for JPEG-compressed magenta edges
    soft_bg = (magenta_score > 58.0) & (r > 110.0) & (b > 110.0) & (g < 150.0)

    h, w = r.shape
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if soft_bg[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if soft_bg[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if soft_bg[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if soft_bg[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and soft_bg[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    mask = visited | is_bg
    alpha = np.where(mask, 0, 255).astype(np.uint8)
    out = rgb.copy()

    # Despill magenta tint along 1-2px outer rim of foreground
    rim = np.zeros_like(mask)
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        rim |= np.roll(np.roll(mask, dy, axis=0), dx, axis=1)
    rim &= ~mask
    sp = rim & (magenta_score > 20.0)
    if np.any(sp):
        avg_rb = 0.5 * (out[:, :, 0].astype(np.float32) + out[:, :, 2].astype(np.float32))
        out[:, :, 0] = np.where(sp, np.minimum(out[:, :, 0], g + 18.0), out[:, :, 0]).astype(np.uint8)
        out[:, :, 2] = np.where(sp, np.minimum(out[:, :, 2], g + 18.0), out[:, :, 2]).astype(np.uint8)
        _ = avg_rb

    return np.dstack([out, alpha])


def slice_strip(src_path: str, cols: int, cell_w: int, cell_h: int, pad_bottom: int = 8, max_fill_h: float = 0.90) -> list[Image.Image]:
    im = Image.open(src_path).convert("RGB")
    rgba = remove_magenta_bg(np.array(im))
    w = rgba.shape[1]
    occ = (rgba[:, :, 3] > 20).sum(axis=0)
    step = w / float(cols)
    cuts = [0]
    for k in range(1, cols):
        cx = int(round(k * step))
        lo = max(cuts[-1] + 20, cx - 50)
        hi = min(w - 20, cx + 50)
        cuts.append(cx if hi <= lo else lo + int(np.argmin(occ[lo:hi])))
    cuts.append(w)

    # First pass: compute consistent height scale across all frames in the strip
    crops = []
    max_h = 1
    max_w = 1
    for i in range(cols):
        sub = rgba[:, cuts[i]:cuts[i + 1]]
        ys, xs = np.where(sub[:, :, 3] > 20)
        if len(xs) == 0:
            crops.append(None)
            continue
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        c = Image.fromarray(sub[y0:y1, x0:x1], mode="RGBA")
        crops.append(c)
        max_h = max(max_h, c.height)
        max_w = max(max_w, c.width)

    scale = min((cell_w - 16) / float(max_w), (cell_h * max_fill_h) / float(max_h))
    cells = []
    for c in crops:
        cell = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
        if c is not None:
            nw = max(1, int(round(c.width * scale)))
            nh = max(1, int(round(c.height * scale)))
            res = c.resize((nw, nh), Image.Resampling.LANCZOS)
            cell.alpha_composite(res, ((cell_w - nw) // 2, cell_h - pad_bottom - nh))
        cells.append(cell)
    return cells


def save_strip(cells: list[Image.Image], out_path: str) -> None:
    cw, ch = cells[0].size
    sheet = Image.new("RGBA", (cw * len(cells), ch), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        sheet.alpha_composite(c, (i * cw, 0))
    sheet.save(out_path)
    print("OK", os.path.basename(out_path), sheet.size)


def recolor_lyra_to_aurora(lyra_img: Image.Image) -> Image.Image:
    """Shift Lyra's cool silver hair & mint robe toward Aurora's golden-blonde hair & white/gold healer look."""
    arr = np.array(lyra_img).astype(np.float32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    fg = a > 20
    # Mint/teal robe -> soft pearl-white with subtle sky-gold brightness
    is_mint = fg & (g > r + 8.0) & (g > b - 10.0) & (r < 215.0) & (g > 110.0)
    r[is_mint] = np.clip(r[is_mint] * 1.15 + 32.0, 0, 255)
    g[is_mint] = np.clip(g[is_mint] * 1.05 + 22.0, 0, 255)
    b[is_mint] = np.clip(b[is_mint] * 1.10 + 26.0, 0, 255)

    # Silver/cool hair (upper 45% of sprite, low saturation, medium-bright) -> warm golden blonde!
    h = arr.shape[0]
    yy = np.arange(h)[:, None]
    sat = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    is_hair = fg & (yy < int(h * 0.48)) & (sat < 38.0) & (lum > 115.0) & (lum < 238.0)
    r[is_hair] = np.clip(lum[is_hair] * 1.14 + 28.0, 0, 255)
    g[is_hair] = np.clip(lum[is_hair] * 0.96 + 10.0, 0, 255)
    b[is_hair] = np.clip(lum[is_hair] * 0.50, 0, 255)

    out = np.dstack([r, g, b, a]).astype(np.uint8)
    return Image.fromarray(out, mode="RGBA")


def draw_light_effect(canvas: Image.Image, kind: str, t: float, cx: int, cy: int) -> None:
    d = ImageDraw.Draw(canvas, "RGBA")
    if kind == "glow":
        # Crisp small 4-point golden star shimmer (no giant pale circle!)
        r_big = int(10 + 5 * math.sin(t * math.tau))
        r_sm = max(3, r_big // 3)
        star = [
            (cx, cy - r_big), (cx + r_sm, cy - r_sm), (cx + r_big, cy), (cx + r_sm, cy + r_sm),
            (cx, cy + r_big), (cx - r_sm, cy + r_sm), (cx - r_big, cy), (cx - r_sm, cy - r_sm),
        ]
        d.polygon(star, fill=(255, 238, 130, 215), outline=(255, 255, 230, 240))
    elif kind == "wings":
        # Feathered curved golden-light angel wings
        lift = int(8 * math.sin(t * math.pi))
        for side in (-1, 1):
            for fi, (ox, oy, rx, ry) in enumerate([(26, -14 - lift, 28, 11), (36, 0 - lift // 2, 26, 9), (28, 14, 20, 8)]):
                ex = cx + side * ox
                ey = cy + oy
                d.ellipse((ex - rx, ey - ry, ex + rx, ey + ry), fill=(255, 248, 205, 190 - fi * 28), outline=(145, 225, 255, 220))
    elif kind == "attack":
        ang0 = -75 + t * 140
        bbox = (cx - 10, cy - 82, cx + 118, cy + 72)
        d.arc(bbox, start=ang0, end=ang0 + 95, fill=(255, 235, 130, 220), width=10)
        d.arc((cx - 4, cy - 72, cx + 108, cy + 62), start=ang0 + 10, end=ang0 + 80, fill=(120, 240, 255, 190), width=5)
    elif kind == "dash":
        for k in range(5):
            px = cx - 30 - k * 16
            py = cy + int(math.sin(t * 9 + k) * 18)
            d.ellipse((px - 10 + k, py - 5, px + 10 - k, py + 5), fill=(255, 238, 150, max(20, 160 - k * 28)))


def transform_pose(base: Image.Image, cw: int, ch: int, scale_x: float = 1.0, scale_y: float = 1.0, rot_deg: float = 0.0, dx: int = 0, dy: int = 0, brighten: float = 1.0) -> Image.Image:
    im = base
    if abs(brighten - 1.0) > 0.02:
        rgb = ImageEnhance.Brightness(im.convert("RGB")).enhance(brighten)
        rgb.putalpha(im.getchannel("A"))
        im = rgb
    nw = max(8, int(round(im.width * scale_x)))
    nh = max(8, int(round(im.height * scale_y)))
    im = im.resize((nw, nh), Image.Resampling.LANCZOS)
    if abs(rot_deg) > 0.2:
        im = im.rotate(rot_deg, resample=Image.Resampling.BICUBIC, expand=True)
    cell = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    px = (cw - im.width) // 2 + dx
    py = ch - 10 - im.height + dy
    cell.alpha_composite(im, (px, py))
    return cell


def build_aurora_front(lyra_cell: Image.Image) -> None:
    # Crop tight around Lyra & recolor to Aurora (blonde + pearl white/gold)
    arr = np.array(lyra_cell)
    ys, xs = np.where(arr[:, :, 3] > 20)
    tight = Image.fromarray(arr[ys.min():ys.max() + 1, xs.min():xs.max() + 1], mode="RGBA")
    aurora_base = recolor_lyra_to_aurora(tight)
    # Resize to fit 320x256 cell matching existing heroes (~210px tall)
    s = 212.0 / aurora_base.height
    aurora_base = aurora_base.resize((int(round(aurora_base.width * s)), 212), Image.Resampling.LANCZOS)

    cw, ch = 320, 256
    cols, rows = 8, 6
    sheet = Image.new("RGBA", (cw * cols, ch * rows), (0, 0, 0, 0))

    # Row 0: parado (8 frames)
    for i in range(8):
        t = i / 8.0
        sy = 1.0 + 0.025 * math.sin(t * math.tau)
        sx = 1.0 - 0.012 * math.sin(t * math.tau)
        cell = transform_pose(aurora_base, cw, ch, sx, sy, 0.0, 0, 0)
        draw_light_effect(cell, "glow", t, cw // 2 + 40, ch // 2 - 58)
        sheet.alpha_composite(cell, (i * cw, 0 * ch))

    # Row 1: correr (8 frames)
    for i in range(8):
        t = i / 8.0
        bob = int(-abs(math.sin(t * math.tau)) * 14)
        rot = -6.0 + math.sin(t * math.tau) * 3.0
        sx = 1.0 + 0.03 * math.cos(t * math.tau * 2)
        sy = 1.0 - 0.02 * math.cos(t * math.tau * 2)
        cell = transform_pose(aurora_base, cw, ch, sx, sy, rot, int(math.sin(t * math.tau) * 4), bob)
        sheet.alpha_composite(cell, (i * cw, 1 * ch))

    # Row 2: pular (3 frames — golden wings open on frame 1 & 2!)
    for i in range(3):
        cell = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        if i >= 1:
            draw_light_effect(cell, "wings", i / 2.0, cw // 2, ch // 2 - 12)
        p = transform_pose(aurora_base, cw, ch, 0.96, 1.06 if i == 0 else 1.02, -4.0 if i > 0 else 0.0, 0, -14 if i > 0 else -4)
        cell.alpha_composite(p)
        sheet.alpha_composite(cell, (i * cw, 2 * ch))

    # Row 3: atacar (7 frames — radiant golden healing/light sweep)
    for i in range(7):
        t = i / 6.0
        rot = 10.0 - 22.0 * math.sin(t * math.pi)
        dx = int(math.sin(t * math.pi) * 20)
        cell = transform_pose(aurora_base, cw, ch, 1.03, 0.99, rot, dx, 0, 1.0 + 0.14 * math.sin(t * math.pi))
        if 1 <= i <= 5:
            draw_light_effect(cell, "attack", (i - 1) / 4.0, cw // 2 + 12, ch // 2 - 8)
        sheet.alpha_composite(cell, (i * cw, 3 * ch))

    # Row 4: dano (2 frames)
    for i in range(2):
        cell = transform_pose(aurora_base, cw, ch, 0.97, 0.96, 14.0 if i == 0 else 8.0, -10 if i == 0 else -6, 0, 1.55 if i == 0 else 1.2)
        sheet.alpha_composite(cell, (i * cw, 4 * ch))

    # Row 5: investida (4 frames)
    for i in range(4):
        t = i / 3.0
        cell = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        draw_light_effect(cell, "dash", t, cw // 2 - 8, ch // 2 + 12)
        p = transform_pose(aurora_base, cw, ch, 1.05, 0.95, -14.0, 14, -8, 1.12)
        cell.alpha_composite(p)
        sheet.alpha_composite(cell, (i * cw, 5 * ch))

    sheet.save(os.path.join(ASSETS, "aurora.png"))
    print("OK aurora.png", sheet.size)


def main() -> None:
    # 1. Rei Saga (4-frame animated idle)
    rei_cells = slice_strip(REI_SHEET, 4, 256, 288, pad_bottom=8, max_fill_h=0.90)
    save_strip(rei_cells, os.path.join(ASSETS, "rei_saga_idle.png"))

    # 2. Rainha Krishina (4-frame animated idle)
    rainha_cells = slice_strip(RAINHA_SHEET, 4, 256, 288, pad_bottom=8, max_fill_h=0.90)
    save_strip(rainha_cells, os.path.join(ASSETS, "rainha_krishina_idle.png"))

    # 3. 5 Village NPCs
    npc_cells = slice_strip(TOWN_NPCS, 5, 256, 288, pad_bottom=8, max_fill_h=0.92)
    nomes_npcs = ["npc_weslley.png", "npc_lyra.png", "npc_magnus.png", "npc_estanislau.png", "npc_flora.png"]
    for c, fname in zip(npc_cells, nomes_npcs):
        c.save(os.path.join(ASSETS, fname))
        print("OK", fname, c.size)

    # 4. Aurora (4th Hero - Healer / Clerigo)
    port = Image.open(AURORA_PORTRAIT).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
    port.save(os.path.join(ASSETS, "retrato_aurora.png"))
    print("OK retrato_aurora.png (512, 512)")

    back_cells = slice_strip(AURORA_BACK, 4, 320, 256, pad_bottom=8, max_fill_h=0.88)
    save_strip(back_cells, os.path.join(ASSETS, "costas_aurora.png"))

    build_aurora_front(npc_cells[1])


if __name__ == "__main__":
    main()
