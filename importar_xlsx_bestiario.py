import json
import os
import zipfile
import xml.etree.ElementTree as ET

XLSX_PATH = r"C:\Users\sagal\.gemini\antigravity\brain\9b4191a0-4797-4aa2-a276-3915565f51d8\.user_uploaded\media_1798570419515_34d2b985.xlsx"
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(BASE_DIR, "data")
JSON_PATH = os.path.join(DATA_DIR, "bestiario_1500.json")

NS = {"s": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}


def read_sheet_rows(z: zipfile.ZipFile, path: str) -> list[dict[str, str]]:
    root = ET.fromstring(z.read(path))
    rows = []
    for row in root.findall(".//s:sheetData/s:row", NS):
        vals = {}
        for c in row.findall("s:c", NS):
            ref = c.attrib.get("r", "")
            col = "".join(ch for ch in ref if ch.isalpha())
            is_el = c.find("s:is/s:t", NS)
            v_el = c.find("s:v", NS)
            if is_el is not None:
                vals[col] = is_el.text or ""
            elif v_el is not None:
                vals[col] = v_el.text or ""
            else:
                vals[col] = ""
        if vals:
            rows.append(vals)
    return rows


def to_int(val: str, default: int = 0) -> int:
    try:
        return int(round(float(val)))
    except (ValueError, TypeError):
        return default


def to_float(val: str, default: float = 0.0) -> float:
    try:
        return float(val)
    except (ValueError, TypeError):
        return default


def slug(s: str) -> str:
    return (
        s.lower()
        .replace(" ", "_")
        .replace(",", "")
        .replace("'", "")
        .replace("ã", "a")
        .replace("á", "a")
        .replace("à", "a")
        .replace("â", "a")
        .replace("é", "e")
        .replace("ê", "e")
        .replace("í", "i")
        .replace("ó", "o")
        .replace("ô", "o")
        .replace("õ", "o")
        .replace("ú", "u")
        .replace("ç", "c")
    )


def main() -> None:
    with open(JSON_PATH, "r", encoding="utf-8") as f:
        atual = json.load(f)

    # Mapeamento de IDs estaveis dos chefes existentes no jogo
    chefe_ids = {
        "Slime Rei": "slime_rei",
        "Lobo Alfa de Bell": "lobo_alfa_bell",
        "Aranha Rainha Virella": "aranha_virella",
        "Ent Ancião Sylvar": "ent_sylvar",
        "Bruxa Maldria": "bruxa_maldria",
        "Hidra Nym'Zul": "hidra_nymzul",
        "Minotauro Grom": "minotauro_grom",
        "Golem Vulkar": "golem_vulkar",
        "Verme de Areia Zakar": "verme_zakar",
        "Anúbis, Guardião Solar": "anubis_solar",
        "Cavaleiro Negro Darius": "darius_negro",
        "Arcanista do Eclipse": "arcanista_eclipse",
        "Rainha Corrompida Isolde": "rainha_isolde",
        "Aetherion, Rei Sem Coroa": "aetherion_rei",
    }

    with zipfile.ZipFile(XLSX_PATH) as z:
        # Sheet 1: Bestiario (1.500 mobs exatos)
        s1 = read_sheet_rows(z, "xl/worksheets/sheet1.xml")
        mobs = []
        somente_mvp = 0
        for r in s1[1:]:
            elem = r.get("G", "").strip()
            carta = r.get("U", "").strip()
            drop_pct = to_float(r.get("V", "0"), 0.0)
            if elem in ("Luz", "Trevas") or carta.lower() == "somente mvp":
                carta = "Somente MVP"
                drop_pct = 0.0
                somente_mvp += 1
            agr_raw = r.get("R", "").strip().lower()
            mobs.append({
                "id": r.get("A", "").strip(),
                "nome": r.get("B", "").strip(),
                "level": to_int(r.get("C", "1"), 1),
                "regiao": r.get("D", "").strip(),
                "mapa": r.get("E", "").strip(),
                "familia": r.get("F", "").strip(),
                "elemento": elem,
                "arquetipo": r.get("H", "").strip(),
                "raridade": r.get("I", "").strip(),
                "hp": to_int(r.get("J", "0"), 0),
                "atk": to_int(r.get("K", "0"), 0),
                "def": to_int(r.get("L", "0"), 0),
                "spd": to_float(r.get("M", "1.4"), 1.4),
                "xp": to_int(r.get("N", "0"), 0),
                "gold": round(to_float(r.get("O", "0"), 0.0), 2),
                "percepcao_px": to_int(r.get("P", "200"), 200),
                "respawn_s": to_int(r.get("Q", "30"), 30),
                "agressivo": agr_raw in ("sim", "true", "1", "yes"),
                "habilidade": r.get("S", "").strip(),
                "drop": r.get("T", "").strip(),
                "carta": carta,
                "drop_carta_pct": drop_pct,
            })

        # Sheet 2: Chefes (14 chefes exatos)
        s2 = read_sheet_rows(z, "xl/worksheets/sheet2.xml")
        chefes = []
        for r in s2[1:]:
            nome = r.get("A", "").strip()
            recs = [x.strip() for x in r.get("K", "").split(";") if x.strip()]
            chefes.append({
                "id": chefe_ids.get(nome, slug(nome)),
                "nome": nome,
                "level": to_int(r.get("B", "1"), 1),
                "tipo": r.get("C", "").strip(),
                "regiao": r.get("D", "").strip(),
                "hp": to_int(r.get("E", "1000"), 1000),
                "fases": to_int(r.get("F", "1"), 1),
                "jogadores": to_int(r.get("G", "1"), 1),
                "elemento": r.get("H", "").strip(),
                "mecanicas": r.get("I", "").strip(),
                "fraqueza": r.get("J", "").strip(),
                "recompensas": recs,
                "missao": r.get("L", "").strip(),
                "drop_carta": r.get("M", "").strip(),
            })

        # Sheet 6: Curva (niveis 1..50)
        s6 = read_sheet_rows(z, "xl/worksheets/sheet6.xml")
        curva = {}
        for r in s6[1:]:
            lv_s = r.get("A", "").strip()
            if lv_s.isdigit():
                curva[lv_s] = {
                    "hp": to_int(r.get("B", "0")),
                    "atk": to_int(r.get("C", "0")),
                    "def": to_int(r.get("D", "0")),
                    "xp": to_int(r.get("E", "0")),
                    "spd": to_float(r.get("F", "1.4"), 1.4),
                }

    atual["total_mobs"] = len(mobs)
    atual["mobs"] = mobs
    atual["chefes"] = chefes
    if len(curva) == 50:
        atual["curva"] = curva

    with open(JSON_PATH, "w", encoding="utf-8") as f:
        json.dump(atual, f, ensure_ascii=False, separators=(",", ":"))

    print(
        f"IMPORTADO XLSX -> {len(mobs)} mobs | {len(chefes)} chefes | "
        f"curva={len(curva)} niveis | Somente MVP={somente_mvp}"
    )


if __name__ == "__main__":
    main()
