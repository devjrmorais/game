from collections import deque
import os
import numpy as np
from PIL import Image

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(BASE_DIR, "assets")
os.makedirs(ASSETS, exist_ok=True)

REI_SRC = r"C:\Users\sagal\.gemini\antigravity\brain\9b4191a0-4797-4aa2-a276-3915565f51d8\.user_uploaded\media_1798571739859_06a74424.jpg"
TAM_SRC = r"C:\Users\sagal\.gemini\antigravity\brain\9b4191a0-4797-4aa2-a276-3915565f51d8\.user_uploaded\media_1798571758656_cdcd95e1.jpg"


def keep_largest_component(alpha: np.ndarray) -> np.ndarray:
    h, w = alpha.shape
    fg = alpha > 20
    vis = np.zeros_like(fg)
    best_count = 0
    best_mask = np.zeros_like(fg)
    for sy in range(h):
        for sx in range(w):
            if fg[sy, sx] and not vis[sy, sx]:
                q = deque([(sy, sx)])
                vis[sy, sx] = True
                pts = []
                while q:
                    y, x = q.popleft()
                    pts.append((y, x))
                    for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((ny, nx))
                if len(pts) > best_count:
                    best_count = len(pts)
                    m = np.zeros_like(fg)
                    for py, px in pts:
                        m[py, px] = True
                    best_mask = m
    return np.where(best_mask, alpha, 0).astype(np.uint8)


def remove_rei_bg(rgb: np.ndarray) -> np.ndarray:
    h, w, _ = rgb.shape
    f = rgb.astype(np.float32)
    r, g, b = f[:, :, 0], f[:, :, 1], f[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = f.max(axis=2) - f.min(axis=2)

    # Strictly neutral grey OR soft dusty halo (g>=35, b>=35 keeps dark helmet/undersuit safe; lum<=178 keeps white cape safe!)
    is_grey = (sat <= 20.0) & (lum <= 176.0)
    is_dusty_halo = (g >= 32.0) & (b >= 32.0) & (sat <= 42.0) & (lum <= 178.0) & ((r - g) <= 42.0)
    cand = is_grey | is_dusty_halo

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if cand[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if cand[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if cand[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if cand[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        y, x = q.popleft()
        c = f[y, x]
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and cand[ny, nx]:
                if float(np.abs(f[ny, nx] - c).max()) <= 32.0:
                    visited[ny, nx] = True
                    q.append((ny, nx))

    alpha = np.where(visited, 0, 255).astype(np.uint8)
    alpha = keep_largest_component(alpha)
    return np.dstack([rgb, alpha])


def remove_bg_flat_grey(rgb: np.ndarray, bg_color: np.ndarray, tol: float = 28.0) -> np.ndarray:
    h, w, _ = rgb.shape
    f = rgb.astype(np.float32)
    dist = np.linalg.norm(f - bg_color[None, None, :], axis=2)
    sat = f.max(axis=2) - f.min(axis=2)
    cand = (dist <= tol) & (sat <= 18.0)

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if cand[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if cand[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if cand[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if cand[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    strict_bg = (dist <= 15.0) & (sat <= 11.0)
    alpha = np.where(visited | strict_bg, 0, 255).astype(np.uint8)
    return np.dstack([rgb, alpha])


def trim_and_fit(rgba: np.ndarray, cell_w: int, cell_h: int, pad_bottom: int = 8, max_fill_h: float = 0.92) -> Image.Image:
    ys, xs = np.where(rgba[:, :, 3] > 20)
    if len(xs) == 0:
        return Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    crop = Image.fromarray(rgba[y0:y1, x0:x1], mode="RGBA")
    scale = min((cell_w - 14) / crop.width, (cell_h * max_fill_h) / crop.height)
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
    cell = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    cell.alpha_composite(resized, ((cell_w - nw) // 2, cell_h - pad_bottom - nh))
    return cell


def build_rei() -> None:
    im = Image.open(REI_SRC).convert("RGB")
    arr = np.array(im)
    h, w, _ = arr.shape
    hw, hh = w // 2, h // 2
    quads = [
        arr[0:hh, 0:hw],
        arr[0:hh, hw:w],
        arr[hh:h, 0:hw],
        arr[hh:h, hw:w],
    ]
    cw, ch = 256, 320
    sheet = Image.new("RGBA", (cw * 4, ch), (0, 0, 0, 0))
    for i, q in enumerate(quads):
        rgba = remove_rei_bg(q)
        cell = trim_and_fit(rgba, cw, ch, pad_bottom=8, max_fill_h=0.92)
        sheet.alpha_composite(cell, (i * cw, 0))
        if i == 0:
            cell.save(os.path.join(ASSETS, "rei_frente.png"))
        elif i == 1:
            cell.save(os.path.join(ASSETS, "rei_costas.png"))
    sheet.save(os.path.join(ASSETS, "rei_saga.png"))
    print("OK rei_saga.png", sheet.size)


def build_tamandua_idle_and_sheet() -> None:
    im = Image.open(TAM_SRC).convert("RGB")
    arr = np.array(im)
    bg = np.median(np.vstack([arr[0:10, :].reshape(-1, 3), arr[-10:, :].reshape(-1, 3)]), axis=0)
    rgba = remove_bg_flat_grey(arr, bg, tol=28.0)

    # Exact clean idle sheet (6 frames, 0 clipping!) + full 4-row sheet with per-cell largest component cleanup
    rows = [
        (23, 369, 6),    # idle (clean!)
        (436, 699, 8),   # run
        (731, 1091, 7),  # attack
        (1170, 1463, 5), # hurt/down
    ]
    cw, ch = 192, 224
    cols_max = 8
    sheet = Image.new("RGBA", (cw * cols_max, ch * len(rows)), (0, 0, 0, 0))
    idle_sheet = Image.new("RGBA", (cw * 6, ch), (0, 0, 0, 0))
    w = arr.shape[1]

    for r_idx, (ry0, ry1, count) in enumerate(rows):
        band = rgba[ry0:ry1, :]
        occ = (band[:, :, 3] > 20).sum(axis=0)
        step = w / float(count)
        cuts = [0]
        for k in range(1, count):
            cx = int(round(k * step))
            lo = max(cuts[-1] + 40, cx - 32)
            hi = min(w - 40, cx + 32)
            cuts.append(cx if hi <= lo else lo + int(np.argmin(occ[lo:hi])))
        cuts.append(w)

        scale = (ch * 0.88) / 346.0
        for c_idx in range(count):
            sub = band[:, cuts[c_idx]:cuts[c_idx + 1]].copy()
            # Remove clipped neighbor fragments (tiny disconnected pieces on left/right edges)
            sub[:, :, 3] = keep_largest_component(sub[:, :, 3])
            ys, xs = np.where(sub[:, :, 3] > 20)
            if len(xs) == 0:
                continue
            sx0, sx1 = int(xs.min()), int(xs.max()) + 1
            sy0, sy1 = int(ys.min()), int(ys.max()) + 1
            crop = Image.fromarray(sub[sy0:sy1, sx0:sx1], mode="RGBA")
            s = min(scale, (cw - 8) / max(1.0, float(crop.width)))
            nw = max(1, int(round(crop.width * s)))
            nh = max(1, int(round(crop.height * s)))
            resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
            cell = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            cell.alpha_composite(resized, ((cw - nw) // 2, ch - 8 - nh))
            sheet.alpha_composite(cell, (c_idx * cw, r_idx * ch))
            if r_idx == 0:
                idle_sheet.alpha_composite(cell, (c_idx * cw, 0))

    sheet.save(os.path.join(ASSETS, "tamandua.png"))
    idle_sheet.save(os.path.join(ASSETS, "tamandua_idle.png"))
    print("OK tamandua.png", sheet.size, "| tamandua_idle.png", idle_sheet.size)


if __name__ == "__main__":
    build_rei()
    build_tamandua_idle_and_sheet()
