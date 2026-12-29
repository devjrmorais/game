"""Recorta assets/boss_orig.jpg -> assets/boss.png e separa em camadas articuladas:
- boss_asa_esq.png (pivo ombro esquerdo)
- boss_asa_dir.png (pivo ombro direito)
- boss_pluma.png   (pivo topo do elmo)
- boss_espada.png  (pivo mao direita)
- boss_corpo.png   (armadura, pernas e capa)
"""
from PIL import Image, ImageDraw
import numpy as np


def remove_bg_blobs(arr: np.ndarray, bg_rgb: np.ndarray, dist_th: float, sat_th: float, min_internal: int = 900) -> np.ndarray:
    h, w = arr.shape[:2]
    rgb = arr[..., :3].astype(np.float32)
    dist = np.linalg.norm(rgb - bg_rgb, axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    is_bg = (dist < dist_th) & (sat < sat_th)

    visited = np.zeros((h, w), dtype=bool)
    for y in range(h):
        for x in range(w):
            if is_bg[y, x] and not visited[y, x]:
                stack = [(y, x)]
                visited[y, x] = True
                touches_edge = False
                pts = []
                while stack:
                    cy, cx = stack.pop()
                    pts.append((cy, cx))
                    if cy == 0 or cy == h - 1 or cx == 0 or cx == w - 1:
                        touches_edge = True
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg[ny, nx]:
                            visited[ny, nx] = True
                            stack.append((ny, nx))
                if touches_edge or len(pts) >= min_internal:
                    for py, px in pts:
                        arr[py, px, 3] = 0
    return arr


def poly_mask(size: tuple, pts: list) -> np.ndarray:
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return np.array(m) > 128


def save_layer(arr: np.ndarray, mask: np.ndarray, name: str) -> None:
    out = arr.copy()
    out[~mask, 3] = 0
    Image.fromarray(out).save(f"assets/{name}.png")
    print(f"Saved assets/{name}.png", (out.shape[1], out.shape[0]), "pixels:", int(mask.sum()))


def build_boss():
    im = Image.open("assets/boss_orig.jpg").convert("RGBA")
    arr = np.array(im)
    bg = arr[0, 0, :3].astype(np.float32)
    arr = remove_bg_blobs(arr, bg, dist_th=18.0, sat_th=16.0, min_internal=9999999)
    arr = remove_bg_blobs(arr, bg, dist_th=8.0, sat_th=8.0, min_internal=9000)

    out = Image.fromarray(arr)
    bb = out.getbbox()
    if bb:
        out = out.crop(bb)
    target_h = 380
    sc = target_h / out.height
    out = out.resize((round(out.width * sc), target_h), Image.LANCZOS)
    out.save("assets/boss.png")
    print("Saved assets/boss.png", out.size)

    # Separa camadas mantendo o MESMO canvas (253x380) para encaixe pixel-perfeito no Godot
    full = np.array(out)
    sz = out.size
    a_ok = full[..., 3] > 20
    rgb = full[..., :3].astype(np.int16)

    # Pluma vermelha vibrante (topo do elmo fluindo para a esquerda, acima de y=150)
    is_red_plume = a_ok & (rgb[..., 0] > 80) & ((rgb[..., 0] - rgb[..., 1]) > 42) & ((rgb[..., 0] - rgb[..., 2]) > 35)
    plume_zone = poly_mask(sz, [(8, 0), (148, 0), (148, 60), (92, 150), (8, 150)])
    plume_mask = is_red_plume & plume_zone
    top_plume = a_ok & poly_mask(sz, [(98, 0), (154, 0), (156, 42), (124, 48), (98, 32)])
    plume_mask = plume_mask | top_plume

    # Espada de raio vermelha (corte diagonal abaixo das penas da asa esquerda)
    sword_zone = poly_mask(sz, [(0, 218), (64, 198), (92, 160), (108, 160), (108, 224), (82, 315), (60, 380), (0, 380)])
    sword_mask = a_ok & sword_zone

    # Asa esquerda (sem a pluma, sem o ombro/braco e sem a espada)
    wing_l_zone = poly_mask(sz, [(0, 0), (108, 0), (106, 62), (96, 86), (86, 130), (62, 200), (48, 232), (0, 232)])
    wing_l_mask = a_ok & wing_l_zone & (~plume_mask) & (~sword_mask)

    # Asa direita (preserva o ombro e o braco no corpo!)
    wing_r_zone = poly_mask(sz, [(186, 0), (253, 0), (253, 212), (210, 206), (198, 128), (196, 62), (186, 36)])
    wing_r_mask = a_ok & wing_r_zone

    # Corpo central (com ambos os ombros, bracos, capa e pernas completos!)
    body_mask = a_ok & (~wing_l_mask) & (~wing_r_mask) & (~plume_mask) & (~sword_mask)

    # Reforco: mantem o ombro/braco direito no corpo para nunca deixar buraco ao girar a espada
    save_layer(full, wing_l_mask, "boss_asa_esq")
    save_layer(full, wing_r_mask, "boss_asa_dir")
    save_layer(full, plume_mask, "boss_pluma")
    save_layer(full, sword_mask, "boss_espada")
    save_layer(full, body_mask, "boss_corpo")

    # Preview lado a lado das 5 camadas para conferencia visual
    prev = Image.new("RGBA", (sz[0] * 5, sz[1]), (24, 20, 34, 255))
    for i, nm in enumerate(("boss_asa_esq", "boss_asa_dir", "boss_pluma", "boss_espada", "boss_corpo")):
        lay = Image.open(f"assets/{nm}.png")
        prev.alpha_composite(lay, (i * sz[0], 0))
    prev.convert("RGB").save(r"C:\Users\sagal\.gemini\antigravity\brain\9b4191a0-4797-4aa2-a276-3915565f51d8\scratch\boss_layers_preview.png")


if __name__ == "__main__":
    build_boss()
