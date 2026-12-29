"""Gera spritesheet do Cavaleiro do Dragao, escudo projetil e retratos da tela de login.
Usa apenas PIL e numpy (sem dependencia de scipy).
"""
import math
from PIL import Image, ImageDraw, ImageEnhance
import numpy as np

CELL_W, CELL_H = 320, 256
FOOT_Y = 238
SCALE = 1.15  # iguala altura visual (~161 px) com assets/heroi.png


def remove_white_bg_flood(im: Image.Image, thresh: int = 238) -> Image.Image:
    """Remove fundo branco conectado as bordas (para retratos JPG)."""
    rgba = im.convert("RGBA")
    arr = np.array(rgba)
    h, w = arr.shape[:2]
    rgb = arr[..., :3].astype(np.int16)
    is_bg = (rgb[..., 0] >= thresh) & (rgb[..., 1] >= thresh) & (rgb[..., 2] >= thresh)
    # BFS rapido a partir das bordas
    visited = np.zeros((h, w), dtype=bool)
    stack = []
    for x in range(w):
        if is_bg[0, x]:
            visited[0, x] = True
            stack.append((0, x))
        if is_bg[h - 1, x]:
            visited[h - 1, x] = True
            stack.append((h - 1, x))
    for y in range(h):
        if is_bg[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            stack.append((y, 0))
        if is_bg[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            stack.append((y, w - 1))
    while stack:
        cy, cx = stack.pop()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg[ny, nx]:
                visited[ny, nx] = True
                stack.append((ny, nx))
    arr[visited, 3] = 0
    return Image.fromarray(arr)


def label_components(mask: np.ndarray):
    """Rotula componentes conectados (8-conectividade) sem scipy."""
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


def keep_region_largest_or_near(arr_rgba: np.ndarray, min_area: int = 30) -> Image.Image:
    """Remove pequenos fragmentos soltos de quadros vizinhos."""
    mask = arr_rgba[..., 3] > 20
    labels, sizes = label_components(mask)
    if len(sizes) <= 1:
        return Image.fromarray(arr_rgba)
    out = arr_rgba.copy()
    keep = np.zeros(len(sizes), dtype=bool)
    for lid in range(1, len(sizes)):
        if sizes[lid] >= min_area:
            keep[lid] = True
    # sempre preserva o maior componente
    keep[np.argmax(sizes[1:]) + 1] = True
    out[~keep[labels], 3] = 0
    return Image.fromarray(out)


def keep_largest_component(arr_rgba: np.ndarray) -> Image.Image:
    """Mantem apenas o maior componente conectado (remove pontas de espada vizinhas)."""
    mask = arr_rgba[..., 3] > 20
    labels, sizes = label_components(mask)
    if len(sizes) <= 1:
        return Image.fromarray(arr_rgba)
    out = arr_rgba.copy()
    best = int(np.argmax(sizes[1:]) + 1)
    out[labels != best, 3] = 0
    return Image.fromarray(out)


def crop_with_polygon(src: np.ndarray, y0: int, y1: int, poly_pts: list, min_area: int = 60, largest_only: bool = False) -> Image.Image:
    """Recorta um frame usando poligono preciso dentro da faixa [y0:y1]."""
    h = y1 - y0
    w = src.shape[1]
    pm = Image.new("L", (w, h), 0)
    ImageDraw.Draw(pm).polygon([(x, y - y0) for x, y in poly_pts], fill=255)
    m = np.array(pm) > 128
    sub = src[y0:y1].copy()
    sub[~m, 3] = 0
    im = keep_largest_component(sub) if largest_only else keep_region_largest_or_near(sub, min_area=min_area)
    bbox = im.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()
    return im.crop(bbox) if bbox else im


def crop_band(src: np.ndarray, y0: int, y1: int, x0: int, x1: int, min_area: int = 60, largest_only: bool = False) -> Image.Image:
    return crop_with_polygon(src, y0, y1, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], min_area=min_area, largest_only=largest_only)


def to_cell(frame: Image.Image, scale: float = SCALE, dy: int = 0, align_head: bool = True) -> Image.Image:
    nw = max(1, round(frame.width * scale))
    nh = max(1, round(frame.height * scale))
    f = frame.resize((nw, nh), Image.LANCZOS)
    arr = np.array(f)
    alpha_mask = arr[..., 3] > 140
    ys, xs = np.nonzero(alpha_mask)
    if align_head and len(ys):
        # Centraliza pela cabeca/tronco para evitar saltos horizontais por arcos de espada/poeira
        top_y = int(ys.min())
        bot_y = int(ys.max())
        h_lim = top_y + (bot_y - top_y) * 0.34
        head_xs = xs[ys <= h_lim]
        cx = int(head_xs.mean()) if len(head_xs) else nw // 2
    else:
        body = alpha_mask & (arr[..., :3].mean(axis=2) < 120)
        foot_band = body[int(nh * 0.78):]
        if foot_band.any():
            fxs = np.nonzero(foot_band)[1]
            cx = (int(fxs.min()) + int(fxs.max())) // 2
        elif body.any():
            cx = int(np.nonzero(body)[1].mean())
        else:
            cx = nw // 2
    bot = int(ys.max()) if len(ys) else nh
    q = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    px = max(0, min(CELL_W - nw, CELL_W // 2 - cx))
    py = max(0, min(CELL_H - nh, FOOT_Y - bot + dy))
    q.paste(f, (px, py), f)
    return q


def build_dragon_run(base_cell: Image.Image, n_frames: int = 12) -> list:
    """Corrida suave articulada: tronco fixo sem tremor e pernas em ciclo completo."""
    def peca(pts, pivot):
        m = Image.new("L", base_cell.size, 0)
        ImageDraw.Draw(m).polygon(pts, fill=255)
        p = Image.new("RGBA", base_cell.size, (0, 0, 0, 0))
        p.paste(base_cell, (0, 0), m)
        px, py = pivot
        return p.crop((px - 70, py - 70, px + 70, py + 70))

    # Perna dianteira limpa recortada da propria pose de corrida (base = correr[1] centralizada)
    coxa = peca([(162, 174), (186, 174), (200, 198), (192, 208), (174, 202), (160, 186)], (172, 180))
    canela = peca([(176, 194), (198, 194), (196, 224), (202, 238), (166, 238), (168, 222), (174, 206)], (188, 200))
    # Remove apenas o trecho das pernas antigas (preservando espada e escudo)
    tronco = base_cell.copy()
    tm = Image.new("L", tronco.size, 255)
    ImageDraw.Draw(tm).polygon([(102, 184), (199, 184), (202, 256), (92, 256)], fill=0)
    t_img = Image.new("RGBA", tronco.size, (0, 0, 0, 0))
    t_img.paste(tronco, (0, 0), tm)
    # Limpa eventuais restos isolados das pernas antigas
    tb = np.array(t_img)
    lbl, sz = label_components(tb[..., 3] > 30)
    if len(sz) > 1:
        tb[lbl != (int(np.argmax(sz[1:])) + 1), 3] = 0
    t_img = Image.fromarray(tb)

    T0 = math.degrees(math.atan2(18, 20))   # inclinacao original da coxa (~42 deg)
    C0 = math.degrees(math.atan2(-8, 30))   # inclinacao original da canela (~-15 deg)

    def draw_leg(canvas: Image.Image, hx: float, hy: float, phase: float, dark: bool):
        w = phase * math.tau
        th = 40.0 * math.sin(w) + 6.0
        ca = th - (14.0 + 70.0 * max(0.0, math.cos(w)))
        L = 22.0
        jx = hx + L * math.sin(math.radians(th))
        jy = hy + L * math.cos(math.radians(th))
        for img, ang, x, y in ((canela, ca - C0, jx, jy), (coxa, th - T0, hx, hy)):
            r = img.rotate(ang, Image.BICUBIC, center=(70, 70))
            if dark:
                al = r.getchannel("A")
                r = ImageEnhance.Brightness(r).enhance(0.62)
                r.putalpha(al)
            canvas.alpha_composite(r, (round(x) - 70, round(y) - 70))

    # Centraliza o tronco no eixo da cabeca para casar com parado/atacar
    arr_t = np.array(t_img)
    ys, xs = np.nonzero(arr_t[..., 3] > 160)
    head_lim = int(ys.min()) + (int(ys.max()) - int(ys.min())) * 0.42
    head_cx = float(xs[ys <= head_lim].mean())
    dx_center = round(CELL_W / 2 - head_cx)

    frames = []
    for i in range(n_frames):
        f = i / n_frames
        q = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        bob = round(abs(math.sin(f * math.tau)) * 4.5)
        draw_leg(q, 174, 180 - bob, f + 0.5, True)
        draw_leg(q, 170, 182 - bob, f, False)
        q.alpha_composite(t_img, (0, -bob))
        # Alinha horizontalmente pela cabeca e encosta os pes no FOOT_Y
        qa = np.array(q)
        ays = np.nonzero(qa[..., 3] > 120)[0]
        bot = int(ays.max()) if len(ays) else FOOT_Y
        out = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        out.paste(q, (dx_center, min(0, FOOT_Y - bot) if bot > FOOT_Y else FOOT_Y - bot), q)
        frames.append(out)
    return frames


def build_dragon_sheet():
    src_im = Image.open("assets/folha_dragao.png").convert("RGBA")
    src = np.array(src_im)

    # Row 0: parado (7 quadros, totalmente separados)
    r0_cuts = [0, 162, 307, 449, 588, 725, 873, 1024]
    parado = [crop_band(src, 40, 190, r0_cuts[i], r0_cuts[i + 1]) for i in range(7)]

    # Row 1: correr (8 quadros; cortes inclinados para preservar pontas das espadas)
    r1_y0, r1_y1 = 224, 376
    r1_polys = [
        [(0, r1_y0), (159, r1_y0), (159, r1_y1), (0, r1_y1)],
        [(159, r1_y0), (295, r1_y0), (295, r1_y1), (159, r1_y1)],
        [(295, r1_y0), (423, r1_y0), (423, r1_y1), (295, r1_y1)],
        [(423, r1_y0), (543, r1_y0), (543, r1_y1), (423, r1_y1)],
        [(543, r1_y0), (674, r1_y0), (674, 315), (648, 355), (648, r1_y1), (543, r1_y1)],
        [(674, r1_y0), (792, r1_y0), (792, 315), (766, 355), (766, r1_y1), (648, r1_y1), (648, 355), (674, 315)],
        [(792, r1_y0), (912, r1_y0), (912, 315), (886, 355), (886, r1_y1), (766, r1_y1), (766, 355), (792, 315)],
        [(912, r1_y0), (1024, r1_y0), (1024, r1_y1), (886, r1_y1), (886, 355), (912, 315)],
    ]
    correr = [crop_with_polygon(src, r1_y0, r1_y1, poly, largest_only=True) for poly in r1_polys]

    # Row 2: investida / slide (6 quadros; 0..4 sao dash/slide, 5 eh pose pronta)
    r2_y0, r2_y1 = 412, 568
    r2_cuts = [0, 155, 327, 497, 667, 830, 1024]
    dash = [crop_band(src, r2_y0, r2_y1, r2_cuts[i], r2_cuts[i + 1], min_area=100) for i in range(6)]

    # Row 3: atacar (7 quadros; preserva arcos roxos de espada)
    r3_y0, r3_y1 = 588, 790
    r3_polys = [
        [(0, r3_y0), (139, r3_y0), (139, r3_y1), (0, r3_y1)],
        [(139, r3_y0), (282, r3_y0), (282, r3_y1), (139, r3_y1)],
        [(282, r3_y0), (434, r3_y0), (434, r3_y1), (282, r3_y1)],
        # Arco direito do quadro 3 avanca ate x~614 acima de y~705
        [(434, r3_y0), (618, r3_y0), (618, 710), (576, 742), (576, r3_y1), (434, r3_y1)],
        [(618, r3_y0), (746, r3_y0), (746, 700), (776, 728), (746, 746), (746, r3_y1), (576, r3_y1), (576, 742), (618, 710)],
        [(746, r3_y0), (888, r3_y0), (888, r3_y1), (746, r3_y1), (746, 746), (776, 728), (746, 700)],
        [(888, r3_y0), (1024, r3_y0), (1024, r3_y1), (888, r3_y1)],
    ]
    atacar = [crop_with_polygon(src, r3_y0, r3_y1, poly, largest_only=True) for poly in r3_polys]

    # Row 4: escudo (7 quadros; quadro 3 eh o escudo voador solto!)
    r4_y0, r4_y1 = 826, 990
    r4_cuts = [0, 155, 311, 463, 613, 750, 906, 1024]
    escudo_raw = [crop_band(src, r4_y0, r4_y1, r4_cuts[i], r4_cuts[i + 1], min_area=100) for i in range(7)]

    # Salva escudo projetil limpo (aponta para a direita)
    proj = escudo_raw[3]
    proj.save("assets/escudo_projetil.png")
    print("Saved assets/escudo_projetil.png", proj.size)

    # Linhas finais na mesma ordem de animacoes do jogador.gd (+ escudo na linha 6, guardado na 7, guardar na 8)
    parado_base = to_cell(parado[0], align_head=True)
    parado_cells = [_respira(parado_base, i, 8) for i in range(8)]
    # Corrida suave articulada a partir da pose correr[1] com coordenadas de referencia fixas
    correr_ref = to_cell(correr[1], align_head=False)
    correr_cells = build_dragon_run(correr_ref, 12)
    escudo_cells = [to_cell(escudo_raw[k], align_head=True) for k in (0, 1, 2, 4, 5, 6)]
    guardar_cells, guardado_cells = build_dragon_sheathe(to_cell(parado[0], align_head=False), to_cell(escudo_raw[4], align_head=False))

    # Centraliza tambem guardar/guardado no centro da cabeca
    def recenter_head(seq: list) -> list:
        ref = np.array(seq[-1])
        ys, xs = np.nonzero(ref[..., 3] > 160)
        h_lim = int(ys.min()) + (int(ys.max()) - int(ys.min())) * 0.34
        dx = round(CELL_W / 2 - float(xs[ys <= h_lim].mean()))
        out = []
        for c in seq:
            q = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            q.paste(c, (dx, 0), c)
            out.append(q)
        return out

    guardar_cells = recenter_head(guardar_cells)
    guardado_cells = recenter_head(guardado_cells)

    linhas = [
        parado_cells,                                                   # 0: parado (8)
        correr_cells,                                                   # 1: correr (12 - articulada e suave!)
        [to_cell(correr[1], dy=-6, align_head=True), to_cell(dash[0], dy=-6, align_head=True)],  # 2: pular (2)
        [to_cell(f, align_head=True) for f in atacar],                  # 3: atacar (7)
        [to_cell(atacar[6], align_head=True), parado_base],             # 4: dano (2)
        [to_cell(f, align_head=True) for f in dash[:5]],                # 5: investida (5)
        escudo_cells,                                                   # 6: escudo (6)
        guardado_cells,                                                 # 7: guardado (8)
        guardar_cells,                                                  # 8: guardar (12)
    ]

    max_cols = max(len(r) for r in linhas)
    sheet = Image.new("RGBA", (CELL_W * max_cols, CELL_H * len(linhas)), (0, 0, 0, 0))
    for r_idx, row in enumerate(linhas):
        for c_idx, cell in enumerate(row):
            sheet.paste(cell, (c_idx * CELL_W, r_idx * CELL_H))
    sheet.save("assets/dragao.png")
    print("Saved assets/dragao.png", sheet.size, "rows:", [len(r) for r in linhas])

    # Preview compacto em fundo escuro para inspecao visual
    prev_w, prev_h = 140, 112
    prev = Image.new("RGBA", (prev_w * max_cols, prev_h * len(linhas)), (24, 24, 38, 255))
    pd = ImageDraw.Draw(prev)
    for r_idx, row in enumerate(linhas):
        for c_idx, cell in enumerate(row):
            sm = cell.resize((prev_w, prev_h), Image.LANCZOS)
            prev.alpha_composite(sm, (c_idx * prev_w, r_idx * prev_h))
            pd.rectangle([c_idx * prev_w, r_idx * prev_h, (c_idx + 1) * prev_w - 1, (r_idx + 1) * prev_h - 1], outline=(70, 70, 100, 160))
    prev.convert("RGB").save(r"C:\Users\sagal\.gemini\antigravity\brain\9b4191a0-4797-4aa2-a276-3915565f51d8\scratch\dragao_preview.png")


def _extract_poly(img: Image.Image, pts: list) -> Image.Image:
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img, (0, 0), m)
    bb = out.getbbox()
    return out.crop(bb) if bb else out


def _place_rotated(canvas: Image.Image, piece: Image.Image, center: tuple, angle_deg: float, scale: float, bright: float = 1.0) -> None:
    nw = max(1, round(piece.width * scale))
    nh = max(1, round(piece.height * scale))
    p = piece.resize((nw, nh), Image.LANCZOS)
    if bright != 1.0:
        al = p.getchannel("A")
        p = ImageEnhance.Brightness(p).enhance(bright)
        p.putalpha(al)
    r = p.rotate(angle_deg, Image.BICUBIC, expand=True)
    x = round(center[0] - r.width / 2)
    y = round(center[1] - r.height / 2)
    canvas.alpha_composite(r, (x, y))


def _respira(f: Image.Image, i: int, n: int = 8) -> Image.Image:
    k = 1.0 + 0.015 * math.sin(i / n * math.tau)
    c = f.crop((0, 0, CELL_W, FOOT_Y)).resize((CELL_W, round(FOOT_Y * k)), Image.BICUBIC)
    q = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    q.paste(c, (0, FOOT_Y - c.height))
    q.alpha_composite(f.crop((0, FOOT_Y, CELL_W, CELL_H)), (0, FOOT_Y))
    return q


def build_dragon_sheathe(idle_cell: Image.Image, body_no_shield: Image.Image):
    """Animacao do Cavaleiro do Dragao movendo escudo para as costas e espada para a cintura."""
    # Extrai o escudo (evita pegar pele do rosto no topo) e a espada do parado[0]
    shield_pts = [(158, 150), (176, 144), (192, 138), (222, 142), (223, 184), (204, 224), (176, 206), (158, 174)]
    sword_pts = [(42, 186), (105, 148), (114, 158), (52, 194)]
    shield = _extract_poly(idle_cell, shield_pts)
    sword = _extract_poly(idle_cell, sword_pts)

    # Limpa qualquer pontinha residual de espada no corpo base (escudo[3] ja nao tem escudo)
    body_clean = body_no_shield.copy()
    bd = ImageDraw.Draw(body_clean)
    bd.polygon([(85, 155), (125, 155), (125, 195), (85, 195)], fill=(0, 0, 0, 0))
    # Remove apenas pixels soltos fora da silhueta principal sem apagar o braco/ombro
    body_clean = body_no_shield.copy()
    b_arr = np.array(body_clean)
    # Limpa a pontinha da espada para fora a esquerda do corpo em escudo[3]
    b_arr[156:196, 80:115, 3] = 0
    body_clean = Image.fromarray(b_arr)

    # Bainha alinhada na mesma diagonal da espada (~ -31 graus) para encaixar exatamente
    scab_base = Image.new("RGBA", (sword.width + 18, sword.height + 18), (0, 0, 0, 0))
    sd = ImageDraw.Draw(scab_base)
    sd.line([(12, sword.height + 6), (sword.width + 4, 14)], fill=(38, 24, 52, 255), width=11)
    sd.line([(12, sword.height + 6), (sword.width + 4, 14)], fill=(158, 128, 210, 255), width=3)
    sd.ellipse([sword.width - 2, 10, sword.width + 10, 22], fill=(175, 150, 220, 255))

    def smooth(a, b, f):
        f = f * f * (3.0 - 2.0 * f)
        return a + (b - a) * f

    # Keyframes: (t, sx, sy, s_ang, s_scale, s_back, wx, wy, w_ang, w_scale)
    keys = [
        (0.00, 192, 174,   0, 1.00, False,  96, 170,   0, 1.00),  # posicao de combate
        (0.32, 214, 146, -14, 0.94, False, 114, 176,  14, 0.96),  # levanta escudo / puxa espada para cintura
        (0.60, 170, 116, -24, 0.88, True,  136, 178,  28, 0.92),  # escudo passa por cima e vai atras
        (0.85, 142, 138, -22, 0.90, True,  148, 178,  32, 0.90),  # encaixa nas costas e na cintura
        (1.00, 140, 140, -22, 0.90, True,  148, 178,  32, 0.90),  # repouso
    ]

    def sample(t):
        for k0, k1 in zip(keys, keys[1:]):
            if t <= k1[0]:
                f = (t - k0[0]) / (k1[0] - k0[0])
                return (
                    smooth(k0[1], k1[1], f), smooth(k0[2], k1[2], f),
                    smooth(k0[3], k1[3], f), smooth(k0[4], k1[4], f),
                    (k1[5] if f >= 0.5 else k0[5]),
                    smooth(k0[6], k1[6], f), smooth(k0[7], k1[7], f),
                    smooth(k0[8], k1[8], f), smooth(k0[9], k1[9], f),
                )
        return keys[-1][1:]

    guardar = []
    n_frames = 12
    for i in range(n_frames):
        t = i / (n_frames - 1)
        sx, sy, s_ang, s_sc, s_back, wx, wy, w_ang, w_sc = sample(t)
        q = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        if s_back:
            _place_rotated(q, shield, (sx, sy), s_ang, s_sc, bright=0.86)
        q.alpha_composite(body_clean)
        if not s_back:
            _place_rotated(q, shield, (sx, sy), s_ang, s_sc, bright=1.0)
        # Espada na cintura (com bainha na mesma inclinacao)
        if t >= 0.55:
            _place_rotated(q, scab_base, (wx - 1, wy + 2), w_ang, w_sc)
        _place_rotated(q, sword, (wx, wy), w_ang, w_sc)
        guardar.append(q)

    fim = guardar[-1]
    guardado = [_respira(fim, i, 8) for i in range(8)]
    return guardar, guardado


def remove_neutral_bg_flood(im: Image.Image, lum_thresh: int = 195, sat_thresh: int = 20) -> Image.Image:
    """Remove fundo branco/cinza neutro conectado as bordas (inclui sombra suave no chao)."""
    rgba = im.convert("RGBA")
    arr = np.array(rgba)
    h, w = arr.shape[:2]
    rgb = arr[..., :3].astype(np.int16)
    lum = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    is_bg = (lum >= lum_thresh) & (sat <= sat_thresh)
    visited = np.zeros((h, w), dtype=bool)
    stack = []
    for x in range(w):
        if is_bg[0, x]:
            visited[0, x] = True
            stack.append((0, x))
        if is_bg[h - 1, x] and not visited[h - 1, x]:
            visited[h - 1, x] = True
            stack.append((h - 1, x))
    for y in range(h):
        if is_bg[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            stack.append((y, 0))
        if is_bg[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            stack.append((y, w - 1))
    while stack:
        cy, cx = stack.pop()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg[ny, nx]:
                visited[ny, nx] = True
                stack.append((ny, nx))
    arr[visited, 3] = 0
    return Image.fromarray(arr)


def build_portraits():
    yy, xx = np.mgrid[0:512, 0:512]

    # 1. Cavaleiro do Dragao (arte original em enquadramento de card com vinheta roxa suave, sem serrilhado)
    d_raw = Image.open("assets/retrato_dragao_orig.jpg").convert("RGB")
    d_512 = d_raw.crop((20, 0, 980, 960)).resize((512, 512), Image.LANCZOS)
    o_arr = np.array(d_512, dtype=np.float32)
    # Tinge levemente o fundo claro com lavanda/prata para integrar com a UI escura
    dist = np.sqrt((xx - 256) ** 2 + (yy - 256) ** 2) / 340.0
    vign = np.clip((dist - 0.55) / 0.55, 0.0, 1.0) ** 1.6
    # Escurece suavemente apenas as bordas externas e pixels muito claros de fundo
    tint = np.array([28.0, 18.0, 48.0], dtype=np.float32)
    lum_d = o_arr.mean(axis=2)
    bg_weight = np.clip((lum_d - 200.0) / 50.0, 0.0, 1.0) * 0.25
    mixed = o_arr * (1.0 - bg_weight[..., None]) + np.array([218.0, 206.0, 240.0]) * bg_weight[..., None]
    out_d = mixed * (1.0 - vign[..., None] * 0.72) + tint * (vign[..., None] * 0.72)
    Image.fromarray(np.clip(out_d, 0, 255).astype(np.uint8)).save("assets/retrato_dragao.png")
    print("Saved assets/retrato_dragao.png (512, 512)")

    # 2. Guerreiro do Tigre (limpa botao 'Editar', cabelo solto no canto e sombra branca no chao)
    t_raw = Image.open("assets/retrato_tigre_orig.jpg").convert("RGB")
    t_arr = np.array(t_raw)
    t_arr[0:76, 158:214] = 255
    t_clean = Image.fromarray(t_arr).crop((0, 0, 214, 376))
    # Usa flood fill neutro para remover sombra cinza clara no chao e entre as espadas
    t_rgba = remove_neutral_bg_flood(t_clean, lum_thresh=188, sat_thresh=18)
    # Remove ilhas claras externas isoladas (ex.: sombra residual abaixo do pe esquerdo)
    t_rgba = keep_region_largest_or_near(np.array(t_rgba), min_area=500)
    bg2 = Image.new("RGBA", (512, 512))
    bd2 = ImageDraw.Draw(bg2)
    for y in range(512):
        t = y / 511.0
        r = int(46 + 44 * (1 - abs(t - 0.5) * 1.4))
        g = int(18 + 16 * (1 - t))
        b = int(14 + 12 * (1 - t))
        bd2.line([(0, y), (511, y)], fill=(r, g, b, 255))
    bg2_arr = np.array(bg2, dtype=np.float32)
    glow2 = np.clip(1.0 - np.sqrt((xx - 256) ** 2 + (yy - 250) ** 2) / 260.0, 0.0, 1.0) ** 2.1
    bg2_arr[..., 0] = np.clip(bg2_arr[..., 0] + glow2 * 165, 0, 255)
    bg2_arr[..., 1] = np.clip(bg2_arr[..., 1] + glow2 * 70, 0, 255)
    bg2_arr[..., 2] = np.clip(bg2_arr[..., 2] + glow2 * 15, 0, 255)
    bg2 = Image.fromarray(np.clip(bg2_arr, 0, 255).astype(np.uint8))

    tb = t_rgba.getbbox()
    t_crop = t_rgba.crop(tb) if tb else t_rgba
    sc = 478.0 / t_crop.height
    t_res = t_crop.resize((round(t_crop.width * sc), round(t_crop.height * sc)), Image.LANCZOS)
    bg2.alpha_composite(t_res, ((512 - t_res.width) // 2, 512 - t_res.height - 8))
    bg2.convert("RGB").save("assets/retrato_tigre.png")
    print("Saved assets/retrato_tigre.png (512, 512)")


if __name__ == "__main__":
    build_dragon_sheet()
    build_portraits()
