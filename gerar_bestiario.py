"""Gera os arquivos estruturados em data/ a partir da planilha completa de 6 abas de ETHERIA:
- data/bestiario_1500.json (1.500 mobs com 22 campos, 14 chefes, 5 arquetipos, 12 IAs, curva L1-L50)
- data/regioes.json (6 grandes regioes + 10 submapas iniciais de Aurora AU01..AU10)
- data/elementos.json (vantagens, multiplicadores, raridades e regra critica Luz/Trevas MVP)
"""
import json
import os

# Curva EXATA da aba "Curva" (Level 1..50)
CURVA = {
    1:  (48,   7,   2,   12, 1.40), 2:  (62,   8,   2,   17, 1.40), 3:  (80,   10,  3,   23, 1.40),
    4:  (104,  12,  4,   30, 1.40), 5:  (135,  15,  5,   40, 1.40), 6:  (161,  18,  6,   49, 1.40),
    7:  (191,  21,  7,   58, 1.40), 8:  (227,  24,  8,   70, 1.40), 9:  (270,  28,  10,  84, 1.40),
    10: (321,  33,  11,  101, 1.40), 11: (361, 37,  13,  114, 1.40), 12: (406, 41, 14, 128, 1.40),
    13: (456,  46,  16,  145, 1.40), 14: (512, 51,  18,  163, 1.40), 15: (576, 57, 20, 184, 1.40),
    16: (636,  63,  22,  203, 1.40), 17: (703, 69,  24,  225, 1.40), 18: (776, 76, 27, 249, 1.40),
    19: (857,  84,  30,  275, 1.40), 20: (947, 92,  33,  304, 1.40), 21: (1024, 100, 35, 329, 1.40),
    22: (1107, 108, 38,  356, 1.40), 23: (1197, 116, 41, 386, 1.40), 24: (1295, 126, 44, 417, 1.40),
    25: (1400, 136, 48,  452, 1.40), 26: (1488, 144, 51, 480, 1.40), 27: (1582, 153, 54, 511, 1.40),
    28: (1682, 162, 58,  543, 1.40), 29: (1787, 172, 61, 577, 1.40), 30: (1900, 183, 65, 614, 1.40),
    31: (2007, 193, 69,  649, 1.40), 32: (2120, 204, 73, 686, 1.40), 33: (2240, 215, 77, 725, 1.40),
    34: (2366, 227, 81,  766, 1.40), 35: (2500, 240, 85, 809, 1.40), 36: (2627, 252, 90, 850, 1.40),
    37: (2759, 265, 94,  893, 1.40), 38: (2899, 278, 99, 939, 1.40), 39: (3046, 292, 104, 987, 1.40),
    40: (3200, 307, 109, 1037, 1.40), 41: (3346, 321, 114, 1084, 1.40), 42: (3499, 335, 119, 1134, 1.40),
    43: (3658, 350, 125, 1186, 1.40), 44: (3825, 366, 131, 1240, 1.40), 45: (4000, 383, 137, 1297, 1.40),
    46: (4160, 398, 142, 1349, 1.40), 47: (4326, 414, 148, 1403, 1.40), 48: (4499, 430, 154, 1459, 1.40),
    49: (4678, 447, 160, 1517, 1.40), 50: (4865, 465, 166, 1578, 1.40),
}

REGIOES = [
    {"id": "aurora", "nome": "Campos de Aurora", "curto": "Aurora", "min_lvl": 1, "max_lvl": 9, "qtd_mobs": 270, "tema": "Campos verdes e vila medieval", "clima": "Ensolarado", "elementos": ["Terra", "Natureza"], "cidade": "Vila de Lunaris", "castelo": "Castelo de Aurora", "dungeon": "Mina Abandonada de Bell", "cristal": "Cristal de Aurora", "cores": "Verde, amarelo e azul", "vegetacao": "Papoulas vermelhas, girassóis, sinos azuis, carvalhos, macieiras, trigo dourado", "miniboss": "Slime Rei", "chefe": "Lobo Alfa de Bell", "missao": "O Primeiro Fragmento"},
    {"id": "sylvara", "nome": "Floresta de Sylvara", "curto": "Sylvara", "min_lvl": 10, "max_lvl": 17, "qtd_mobs": 240, "tema": "Floresta encantada", "clima": "Úmido e sombreado", "elementos": ["Natureza", "Vento", "Magia"], "cidade": "Aldeia de Elowen", "castelo": "Castelo de Elowen", "dungeon": "Raízes do Ancião", "cristal": "Cristal da Vida", "cores": "Verde escuro e lilás", "vegetacao": "Cogumelo luminescente, orquídea violeta, lírio de Ether, samambaias, cipós, flor carnívora", "miniboss": "Aranha Rainha Virella", "chefe": "Ent Ancião Sylvar", "missao": "As Raízes que Sussurram"},
    {"id": "nym", "nome": "Pântano de Nym", "curto": "Nym", "min_lvl": 18, "max_lvl": 25, "qtd_mobs": 240, "tema": "Pântano sombrio", "clima": "Chuvoso e nebuloso", "elementos": ["Água", "Veneno", "Trevas"], "cidade": "Refúgio de Morwen", "castelo": "Fortaleza de Morwen", "dungeon": "Cripta dos Afogados", "cristal": "Cristal das Marés", "cores": "Verde musgo e cinza", "vegetacao": "Salgueiro negro, juncos, cogumelo tóxico, lótus espectral, vitórias-régias, árvores retorcidas", "miniboss": "Bruxa Maldria", "chefe": "Hidra Nym'Zul", "missao": "Os Mortos Não Dormem"},
    {"id": "karst", "nome": "Cordilheira de Karst", "curto": "Karst", "min_lvl": 26, "max_lvl": 34, "qtd_mobs": 270, "tema": "Montanhas e minas", "clima": "Frio", "elementos": ["Terra", "Fogo", "Gelo"], "cidade": "Fortaleza de Durkan", "castelo": "Castelo de Durkan", "dungeon": "Minas de Ferro Negro", "cristal": "Cristal da Forja", "cores": "Cinza, branco e laranja", "vegetacao": "Pinheiros, arbustos resistentes, flores de neve, musgos de pedra, cactos de altitude", "miniboss": "Minotauro Grom", "chefe": "Golem Vulkar", "missao": "O Coração da Montanha"},
    {"id": "zahra", "nome": "Deserto de Zahra", "curto": "Zahra", "min_lvl": 35, "max_lvl": 42, "qtd_mobs": 240, "tema": "Deserto e civilização antiga", "clima": "Quente e seco", "elementos": ["Fogo", "Vento", "Luz"], "cidade": "Cidade de Sahar", "castelo": "Palácio de Sahar", "dungeon": "Templo de Anúbis", "cristal": "Cristal Solar", "cores": "Dourado, bege e azul", "vegetacao": "Palmeira de tâmaras, cactos, lírio do deserto, flor de cacto, arbustos secos", "miniboss": "Verme de Areia Zakar", "chefe": "Anúbis, Guardião Solar", "missao": "O Sol Enterrado"},
    {"id": "asterion", "nome": "Reino de Asterion", "curto": "Asterion", "min_lvl": 43, "max_lvl": 50, "qtd_mobs": 240, "tema": "Reino medieval sombrio", "clima": "Chuva, neblina e eclipse", "elementos": ["Trevas", "Fogo", "Magia"], "cidade": "Asterion Baixa", "castelo": "Castelo de Asterion", "dungeon": "Abismo dos Seis Cristais", "cristal": "Cristal do Eclipse", "cores": "Preto, vermelho e roxo", "vegetacao": "Rosas negras, árvores mortas, espinhos, flores de sangue, musgo escuro, trepadeiras corrompidas", "miniboss": "Cavaleiro Negro Darius", "chefe": "Aetherion, Rei Sem Coroa", "missao": "A Guerra dos Fragmentos"},
]

SUBMAPAS_AURORA = [
    {"id": "AU01", "nome": "Vila de Lunaris", "lvl": "1", "tipo": "safe_zone"},
    {"id": "AU02", "nome": "Estrada Sul", "lvl": "1–2", "tipo": "field"},
    {"id": "AU03", "nome": "Fazenda de Thomas", "lvl": "2–3", "tipo": "field"},
    {"id": "AU04", "nome": "Campo dos Girassóis", "lvl": "3–4", "tipo": "field"},
    {"id": "AU05", "nome": "Lago Azul", "lvl": "4–5", "tipo": "field"},
    {"id": "AU06", "nome": "Bosque Pequeno", "lvl": "5–6", "tipo": "field"},
    {"id": "AU07", "nome": "Colina dos Lobos", "lvl": "6–7", "tipo": "field"},
    {"id": "AU08", "nome": "Mina de Bell", "lvl": "7–8", "tipo": "dungeon"},
    {"id": "AU09", "nome": "Castelo de Aurora", "lvl": "8–9", "tipo": "castle"},
    {"id": "AU10", "nome": "Fronteira de Sylvara", "lvl": "9–10", "tipo": "border"},
]

# Todos os 14 CHEFES oficiais da aba "Chefes"
CHEFES = [
    {"id": "slime_rei", "nome": "Slime Rei", "level": 5, "tipo": "Mini-chefe", "regiao": "Aurora", "hp": 1500, "fases": 1, "jogadores": 1, "elemento": "Água", "fraqueza": "Fogo", "mecanicas": "Divide-se em slimes menores; golpe de corpo", "recompensas": ["Carta do Slime Rei", "Espada de Aprendiz", "Fragmentos de Ether"], "missao": "O Primeiro Fragmento", "drop_carta": "Carta de Slime Rei"},
    {"id": "lobo_alfa_bell", "nome": "Lobo Alfa de Bell", "level": 9, "tipo": "Chefe", "regiao": "Aurora", "hp": 5000, "fases": 2, "jogadores": 2, "elemento": "Natureza", "fraqueza": "Fogo", "mecanicas": "Investida Alpha; Uivo do bando; combo de garras; enfurece a 35% de HP", "recompensas": ["Carta do Lobo Alfa", "Escudo de Carvalho", "Cajado de Madeira Arcana", "Fragmentos de Ether"], "missao": "O Primeiro Fragmento", "drop_carta": "Carta de Lobo Alfa de Bell"},
    {"id": "aranha_virella", "nome": "Aranha Rainha Virella", "level": 13, "tipo": "Chefe", "regiao": "Sylvara", "hp": 12000, "fases": 2, "jogadores": 2, "elemento": "Vento", "fraqueza": "Fogo", "mecanicas": "Teia imobilizante; chuva de aranhas; veneno", "recompensas": ["Carta de Virella", "Orbe Verde", "Fragmentos de Ether"], "missao": "As Raízes que Sussurram", "drop_carta": "Carta de Aranha Rainha Virella"},
    {"id": "ent_sylvar", "nome": "Ent Ancião Sylvar", "level": 17, "tipo": "Chefe", "regiao": "Sylvara", "hp": 25000, "fases": 2, "jogadores": 3, "elemento": "Natureza", "fraqueza": "Fogo", "mecanicas": "Invoca raízes; paredes de madeira; sementes explosivas; regenera perto de árvores; fase 2 em 50% HP", "recompensas": ["Carta do Ent Ancião", "Livro de Cura", "Fragmentos de Ether"], "missao": "As Raízes que Sussurram", "drop_carta": "Carta de Ent Ancião Sylvar"},
    {"id": "bruxa_maldria", "nome": "Bruxa Maldria", "level": 21, "tipo": "Chefe", "regiao": "Nym", "hp": 35000, "fases": 2, "jogadores": 3, "elemento": "Trevas", "fraqueza": "Luz", "mecanicas": "Maldições em área; poções venenosas; invoca espectros", "recompensas": ["Carta de Maldria", "Fragmentos de Ether"], "missao": "Os Mortos Não Dormem", "drop_carta": "Carta de Bruxa Maldria"},
    {"id": "hidra_nymzul", "nome": "Hidra Nym'Zul", "level": 25, "tipo": "Chefe", "regiao": "Nym", "hp": 65000, "fases": 2, "jogadores": 4, "elemento": "Veneno", "fraqueza": "Raio", "mecanicas": "Três cabeças independentes; golpes de água; nuvens venenosas; ataque de cauda; fase 2 água subindo", "recompensas": ["Carta de Nym'Zul", "Fragmentos de Ether"], "missao": "Os Mortos Não Dormem", "drop_carta": "Carta de Hidra Nym'Zul"},
    {"id": "minotauro_grom", "nome": "Minotauro Grom", "level": 30, "tipo": "Chefe", "regiao": "Karst", "hp": 110000, "fases": 2, "jogadores": 4, "elemento": "Terra", "fraqueza": "Vento", "mecanicas": "Investidas em linha; machado giratório; golpe de chifre; fúria", "recompensas": ["Carta de Grom", "Equipamento rúnico"], "missao": "O Coração da Montanha", "drop_carta": "Carta de Minotauro Grom"},
    {"id": "golem_vulkar", "nome": "Golem Vulkar", "level": 34, "tipo": "Chefe", "regiao": "Karst", "hp": 190000, "fases": 2, "jogadores": 4, "elemento": "Fogo", "fraqueza": "Água", "mecanicas": "Golpes no chão; queda de rochas; punhos de lava; escudo de pedra; núcleo exposto", "recompensas": ["Carta de Vulkar", "Fragmentos de Ether"], "missao": "O Coração da Montanha", "drop_carta": "Carta de Golem Vulkar"},
    {"id": "verme_zakar", "nome": "Verme de Areia Zakar", "level": 38, "tipo": "Chefe", "regiao": "Zahra", "hp": 300000, "fases": 2, "jogadores": 4, "elemento": "Terra", "fraqueza": "Vento", "mecanicas": "Escava e emerge sob o alvo; engolir; tromba de areia", "recompensas": ["Carta de Zakar", "Fragmentos de Ether"], "missao": "O Sol Enterrado", "drop_carta": "Carta de Verme de Areia Zakar"},
    {"id": "anubis_solar", "nome": "Anúbis, Guardião Solar", "level": 42, "tipo": "Chefe", "regiao": "Zahra", "hp": 480000, "fases": 2, "jogadores": 4, "elemento": "Luz", "fraqueza": "Trevas", "mecanicas": "Teleporte; invoca múmias; raio solar; escudos de luz; fase 2 arena destruída", "recompensas": ["Carta de Anúbis", "Fragmentos lendários"], "missao": "O Sol Enterrado", "drop_carta": "Carta de Anúbis"},
    {"id": "darius_negro", "nome": "Cavaleiro Negro Darius", "level": 45, "tipo": "Chefe", "regiao": "Asterion", "hp": 750000, "fases": 2, "jogadores": 4, "elemento": "Trevas", "fraqueza": "Luz", "mecanicas": "Investidas; escudo de trevas; golpes em área; invoca cavaleiros", "recompensas": ["Carta de Darius", "Espada do Eclipse"], "missao": "A Guerra dos Fragmentos", "drop_carta": "Carta de Cavaleiro Negro Darius"},
    {"id": "arcanista_eclipse", "nome": "Arcanista do Eclipse", "level": 47, "tipo": "Chefe", "regiao": "Asterion", "hp": 1200000, "fases": 2, "jogadores": 4, "elemento": "Magia", "fraqueza": "Luz", "mecanicas": "Projéteis mágicos; portais; explosões de Ether; reduz visibilidade", "recompensas": ["Carta do Arcanista", "Livro dos Seis Elementos"], "missao": "A Guerra dos Fragmentos", "drop_carta": "Carta de Arcanista do Eclipse"},
    {"id": "rainha_isolde", "nome": "Rainha Corrompida Isolde", "level": 49, "tipo": "Chefe", "regiao": "Asterion", "hp": 1800000, "fases": 2, "jogadores": 4, "elemento": "Trevas", "fraqueza": "Luz", "mecanicas": "Projeção corrompida; invoca paladinos caídos; lamento em área", "recompensas": ["Carta de Isolde", "Fragmentos lendários"], "missao": "A Guerra dos Fragmentos", "drop_carta": "Carta de Rainha Corrompida Isolde"},
    {"id": "aetherion_rei", "nome": "Aetherion, Rei Sem Coroa", "level": 50, "tipo": "Chefe Final", "regiao": "Asterion", "hp": 3500000, "fases": 3, "jogadores": 4, "elemento": "Magia", "fraqueza": "Raio", "mecanicas": "Fase 1: O Cavaleiro (espada gigante, contra-ataque, escudo). Fase 2: O Eclipse (arena escura, portais, explosões). Fase 3: Forma Primordial (plataformas destruídas, seis elementos, cristais cooperativos).", "recompensas": ["Carta lendária de Aetherion", "Espada do Eclipse", "Escudo de Asterion", "Cajado Primordial", "Livro dos Seis Elementos", "Orbes do Vazio", "Título Salvador de Etheria"], "missao": "A Guerra dos Fragmentos", "drop_carta": "Carta de Aetherion"},
]

ARQUETIPOS = [
    {"nome": "Equilibrado", "hp_m": 1.00, "atk_m": 1.00, "def_m": 1.00, "spd": 1.40, "xp_m": 1.00, "perfil": "Versátil", "desc": "Padrão de referência equilibrado em HP, ATK e DEF."},
    {"nome": "Ágil", "hp_m": 0.80, "atk_m": 1.10, "def_m": 0.85, "spd": 1.65, "xp_m": 1.05, "perfil": "Rápido e frágil", "desc": "Ataca primeiro, esquiva muito e morre rápido."},
    {"nome": "Resistente", "hp_m": 1.65, "atk_m": 0.75, "def_m": 1.50, "spd": 1.20, "xp_m": 1.20, "perfil": "Tanque", "desc": "HP e defesa elevados, movimentação lenta."},
    {"nome": "Mágico", "hp_m": 0.90, "atk_m": 1.15, "def_m": 0.85, "spd": 1.30, "xp_m": 1.15, "perfil": "Dano elemental", "desc": "Ataques elementais, projéteis e maldições à distância."},
    {"nome": "Agressivo", "hp_m": 1.10, "atk_m": 1.35, "def_m": 0.90, "spd": 1.55, "xp_m": 1.25, "perfil": "DPS puro", "desc": "Dano elevado, perseguição intensa e alto impacto."},
]

COMPORTAMENTOS_IA = [
    ("Passivo", "Não inicia combate; só reage se for atacado."),
    ("Agressivo", "Detecta o jogador e ataca imediatamente até o limite territorial."),
    ("Territorial", "Defende uma área fixa e recua se o alvo fugir."),
    ("Fugitivo", "Foge ao perder vida ou ao ver o grupo."),
    ("Grupo", "Age em bando e chama aliados próximos."),
    ("Patrulha", "Caminha entre pontos fixos e ataca quem cruza a rota."),
    ("Emboscada", "Fica oculto e ataca pelas costas com bônus."),
    ("Mágico", "Mantém distância e usa projéteis elementais."),
    ("Tanque", "Bloqueia caminhos absorvendo dano."),
    ("Suporte", "Cura ou fortalece monstros aliados."),
    ("Invocador", "Invoca monstros menores durante a luta."),
    ("Chefe", "Possui fases, telegrafia e mecânicas próprias."),
]

ELEMENTOS_JSON = {
    "bonus_cartas": {
        "Fogo": "STR +2 / INT +2 (dano em área e queimadura)",
        "Água": "INT +2 / AGI +2 (cura e controle)",
        "Terra": "VIT +3 (sustentação e HP)",
        "Vento": "AGI +3 (mobilidade e esquiva)",
        "Luz": "INT +4 (purificação — só cai de MVP!)",
        "Trevas": "Dano sombrio (só cai de MVP!)",
    },
    "vantagens": {
        "Fogo": ["Natureza", "Gelo"],
        "Água": ["Fogo"],
        "Terra": ["Raio"],
        "Vento": ["Terra"],
        "Raio": ["Água"],
        "Veneno": ["Natureza", "Equilibrado"],
        "Gelo": ["Fogo"],
        "Luz": ["Trevas"],
        "Trevas": ["Luz"],
    },
    "multiplicadores": {
        "fraqueza": 1.25,
        "neutro": 1.00,
        "resistencia": 0.80,
        "alta_resistencia": 0.60,
    },
    "raridades": {
        "Comum": {"cor": "#9ca3af", "drop_pct": 5.0},
        "Incomum": {"cor": "#4ade80", "drop_pct": 2.0},
        "Rara": {"cor": "#60a5fa", "drop_pct": 0.8},
        "Épica": {"cor": "#c084fc", "drop_pct": 0.3},
        "Lendária": {"cor": "#fbbf24", "drop_pct": 0.1},
        "Mítica": {"cor": "#f87171", "drop_pct": 0.05},
    },
    "regra_critica_mvp": "Monstros e chefes de elemento Luz ou Trevas NÃO dropam carta em mob comum (Somente MVP, 0%).",
    "escala_grupo_hp": {"1": 1.00, "2": 1.65, "3": 2.20, "4": 2.70},
}

SUFIXOS = {"Aurora": "Orvalho", "Sylvara": "Elífia", "Nym": "Pútrido", "Karst": "Rúnico", "Zahra": "Solar", "Asterion": "Eclipse"}

ESPECIES = {
    "Aurora": ["Fada", "Rato", "Bandido", "Espírito do Campo", "Lobo Cinzento", "Cervo Branco", "Cão Selvagem", "Besouro Couraçado", "Fada Anciã", "Fazendeiro Corrompido", "Vespão", "Goblin", "Urubu", "Tartaruga", "Coelho", "Besouro", "Javali Furioso", "Salteador", "Caracol Gigante", "Sílfide", "Corvo", "Serpente", "Javali", "Abelha", "Touro", "Fogo-Fátuo", "Lesma", "Duende", "Lobo Alfa", "Guardião de Aurora"],
    "Sylvara": ["Dríade", "Esquilo", "Elfo Renegado", "Sílfide", "Cervo", "Unicórnio", "Aranha Gigante", "Ent Jovem", "Flor de Ether", "Caçador Furtivo", "Pantera", "Goblin da Mata", "Planta Carnívora", "Tronco Vivo", "Lobo da Mata", "Mariposa", "Vespa Gigante", "Sacerdote de Elowen", "Besouro de Casca", "Espírito da Floresta", "Sapo", "Lobo Atroz", "Pica-Pau", "Jaguar", "Tartaruga de Musgo", "Cogumelo Luminescente", "Serpente Verde", "Elemental de Vento", "Aranha Rainha", "Guardião das Raízes"],
    "Nym": ["Espectro", "Sapo Venenoso", "Cultista", "Fogo-Fátuo", "Serpente d'Água", "Lótus Espectral", "Aranha de Lama", "Casco de Lodo", "Dama do Lago", "Necromante", "Crocodilo Atroz", "Pescador Amaldiçoado", "Vespa do Lodo", "Tartaruga do Brejo", "Jacaré", "Morcego", "Lobo do Brejo", "Saqueador do Pântano", "Golem de Lama", "Bruxa Menor", "Caranguejo", "Enguia Elétrica", "Sanguessuga", "Garça Sombria", "Tronco Alagado", "Elemental de Água", "Rato do Lodo", "Wisp do Pântano", "Bruxa do Pântano", "Hidra Jovem"],
    "Karst": ["Elemental de Pedra", "Cabra Montana", "Anão Renegado", "Elemental de Fogo", "Lobo Branco", "Dragão de Gelo", "Troll", "Golem de Pedra", "Elemental Rúnico", "Minerador Corrompido", "Ogro", "Mercenário Rúnico", "Lobo das Neves", "Golem de Ferro", "Urso das Neves", "Corvo Negro", "Urso Atroz", "Xamã de Karst", "Casca de Granito", "Espírito da Forja", "Águia", "Escorpião de Rocha", "Lagarto de Rocha", "Rato de Mina", "Tartaruga Rúnica", "Salamandra Ígnea", "Morcego de Caverna", "Golem Rúnico", "Minotauro Menor", "Golem de Forja"],
    "Zahra": ["Múmia", "Escorpião", "Nômade Saqueador", "Espírito Solar", "Abutre", "Fênix Solar", "Verme de Areia", "Esfinge Menor", "Gênio da Lâmpada", "Sacerdote de Anúbis", "Escorpião Gigante", "Mercador Corrompido", "Serpente Colossal", "Colosso de Pedra", "Camelo Selvagem", "Serpente do Deserto", "Múmia Furiosa", "Salteador das Dunas", "Escaravelho Blindado", "Elemental de Areia", "Falcão", "Grifo do Deserto", "Lagarto Solar", "Rato do Deserto", "Tartaruga do Oásis", "Ifrit Menor", "Escaravelho", "Sacerdote Esquecido", "Verme Colossal", "Guardião do Templo"],
    "Asterion": ["Espectro", "Rato Cinzento", "Paladino Caído", "Elemental de Trevas", "Corvo Espectral", "Dragão do Eclipse", "Cavaleiro Caído", "Armadura Animada", "Anjo Caído", "Cultista do Eclipse", "Aberração", "Nobre Corrompido", "Vampiro", "Golem de Obsidiana", "Lobo Sombrio", "Morcego Vampiro", "Lobo Corrompido", "Carrasco de Asterion", "Colosso de Trevas", "Mago Caído", "Cão Sarnento", "Gárgula", "Aranha Negra", "Serpente de Ossos", "Casca de Basalto", "Bruxo do Eclipse", "Larva do Abismo", "Chama Negra", "Senhor das Trevas", "Cavaleiro do Eclipse"],
}

SUBMAPA_BASE = {
    "Aurora": ["AU01 Vila de Lunaris", "AU02 Estrada Sul", "AU03 Fazenda de Thomas", "AU04 Campo dos Girassóis", "AU05 Lago Azul", "AU06 Bosque Pequeno", "AU07 Colina dos Lobos", "AU08 Mina de Bell", "AU09 Castelo de Aurora", "AU10 Fronteira de Sylvara"],
    "Sylvara": ["SY01 Aldeia de Elowen", "SY02 Cachoeiras de Elowen", "SY03 Raízes do Ancião", "SY04 Ruínas Élficas", "SY05 Clareira Secreta", "SY06 Lago de Água Cristalina", "SY07 Cavernas de Cipó"],
    "Nym": ["NY01 Refúgio de Morwen", "NY02 Pântano Venenoso", "NY03 Cripta dos Afogados", "NY04 Cemitério Inundado", "NY05 Ruínas Submersas", "NY06 Cabana da Bruxa", "NY07 Barco Abandonado"],
    "Karst": ["KA01 Fortaleza de Durkan", "KA02 Minas de Ferro Negro", "KA03 Lago Congelado", "KA04 Área Vulcânica", "KA05 Picos Tempestuosos", "KA06 Ponte de Pedra", "KA07 Cavernas de Cristal"],
    "Zahra": ["ZA01 Cidade de Sahar", "ZA02 Dunas de Sahar", "ZA03 Oásis de Anúbis", "ZA04 Templo de Anúbis", "ZA05 Pirâmides", "ZA06 Deserto Profundo", "ZA07 Ruínas Solares"],
    "Asterion": ["AS01 Asterion Baixa", "AS02 Castelo de Asterion", "AS03 Catacumbas", "AS04 Jardim Morto", "AS05 Abismo dos Seis Cristais", "AS06 Muralha do Eclipse", "AS07 Praça dos Enforcados"],
}

FAMILIAS = ["Criaturas Mágicas", "Animais", "Humanoides", "Criaturas Mágicas", "Animais", "Criaturas Raras", "Criaturas Agressivas", "Criaturas Resistentes", "Criaturas Raras", "Humanoides", "Criaturas Agressivas", "Humanoides", "Criaturas Agressivas", "Criaturas Resistentes", "Animais", "Animais", "Criaturas Agressivas", "Humanoides", "Criaturas Resistentes", "Criaturas Mágicas", "Animais", "Criaturas Agressivas", "Animais", "Animais", "Criaturas Resistentes", "Criaturas Mágicas", "Animais", "Criaturas Mágicas", "Elite", "Elite"]

MODS_FAIXA = ["", "Jovem", "Gigante", "Mutante", "Alfa", "Espectral", "Colossal", "Feral", "Ancião"]

def regiao_por_lvl(lvl: int):
    for r in REGIOES:
        if r["min_lvl"] <= lvl <= r["max_lvl"]:
            return r
    return REGIOES[-1]

def main():
    os.makedirs("data", exist_ok=True)
    mobs = []
    nomes_usados = set()

    for lvl in range(1, 51):
        reg = regiao_por_lvl(lvl)
        rc = reg["curto"]
        elems = reg["elementos"]
        subs = SUBMAPA_BASE[rc]
        sufixo = SUFIXOS[rc]
        b_hp, b_atk, b_def, b_xp, _ = CURVA[lvl]
        local_idx = lvl - reg["min_lvl"]
        mod_txt = MODS_FAIXA[local_idx % len(MODS_FAIXA)]
        gold_base = round(0.85 * (1.10 ** (lvl - 1)), 2)

        for i in range(30):
            especie = ESPECIES[rc][(i + local_idx * 3) % 30]
            if mod_txt and i >= 5:
                nome = f"{especie} {mod_txt} — {sufixo}"
            else:
                nome = f"{especie} — {sufixo}"
            if nome in nomes_usados:
                nome = f"{especie} Nv{lvl} — {sufixo}"
            nomes_usados.add(nome)

            arq = ARQUETIPOS[(i * 3 + 1) % 5]
            is_elite = i >= 28
            is_rare = i in (5, 8)
            if is_elite:
                raridade = "Mítica" if (43 <= lvl <= 47) else ("Lendária" if lvl >= 31 else "Épica")
                mult_r = 1.35
            elif is_rare:
                raridade = "Rara"
                mult_r = 1.15
            elif i in (0, 2, 3, 6, 10, 11, 12, 16, 19, 21, 25, 27):
                raridade = "Incomum"
                mult_r = 1.0
            else:
                raridade = "Comum"
                mult_r = 1.0

            elem = elems[(i + lvl) % len(elems)]
            # REGRA CRITICA DA PLANILHA: Luz e Trevas nao dropam carta em mob comum ("Somente MVP", 0%)
            if elem in ("Luz", "Trevas"):
                carta = "Somente MVP"
                drop_pct = 0.0
            else:
                carta = f"Carta de {nome}"
                drop_pct = ELEMENTOS_JSON["raridades"][raridade]["drop_pct"]

            hp = round(b_hp * arq["hp_m"] * mult_r)
            atk = round(b_atk * arq["atk_m"] * mult_r)
            df = round(b_def * arq["def_m"] * mult_r)
            xp = round(b_xp * arq["xp_m"] * (1.35 if is_elite else (1.15 if is_rare else 1.0)))
            sub_idx = min(len(subs) - 1, (local_idx * 2 + (i // 10)) % len(subs))

            mobs.append({
                "id": f"mob_{rc.lower()}_{lvl}_{i + 1:02d}",
                "nome": nome,
                "level": lvl,
                "regiao": rc,
                "mapa": subs[sub_idx],
                "familia": FAMILIAS[i],
                "elemento": elem,
                "arquetipo": arq["nome"],
                "raridade": raridade,
                "hp": hp,
                "atk": atk,
                "def": df,
                "spd": arq["spd"],
                "xp": xp,
                "gold": gold_base,
                "percepcao_px": 180 + ((lvl * 7 + i * 13) % 121),
                "respawn_s": (300 + lvl * 5) if (is_elite or is_rare) else (20 + (i * 11 + lvl * 3) % 41),
                "agressivo": (arq["nome"] == "Agressivo") or ((i + lvl) % 4 == 0),
                "carta": carta,
                "drop_carta_pct": drop_pct,
            })

    with open("data/regioes.json", "w", encoding="utf-8") as f:
        json.dump({"regioes": REGIOES, "submapas_aurora": SUBMAPAS_AURORA}, f, ensure_ascii=False, indent=2)

    with open("data/elementos.json", "w", encoding="utf-8") as f:
        json.dump(ELEMENTOS_JSON, f, ensure_ascii=False, indent=2)

    payload = {
        "titulo": "ETHERIA — A Guerra dos Fragmentos",
        "total_mobs": len(mobs),
        "total_niveis": 50,
        "mobs_por_nivel": 30,
        "mapas": [{"nome": r["curto"], "nome_completo": r["nome"], "min_lvl": r["min_lvl"], "max_lvl": r["max_lvl"], "qtd": r["qtd_mobs"]} for r in REGIOES],
        "arquetipos": [a["nome"] for a in ARQUETIPOS],
        "arquetipos_info": ARQUETIPOS,
        "comportamentos_ia": [{"nome": n, "desc": d} for n, d in COMPORTAMENTOS_IA],
        "curva": {str(k): {"hp": v[0], "atk": v[1], "def": v[2], "xp": v[3], "spd": v[4]} for k, v in CURVA.items()},
        "chefes": CHEFES,
        "mobs": mobs,
    }
    with open("data/bestiario_1500.json", "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))

    mvp_blocked = sum(1 for m in mobs if m["carta"] == "Somente MVP")
    print(f"OK! {len(mobs)} mobs unicos | {len(CHEFES)} chefes | {len(REGIOES)} regioes | Somente MVP (Luz/Trevas)={mvp_blocked}")

if __name__ == "__main__":
    main()
