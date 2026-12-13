#!/usr/bin/env python3
"""Gera assets/demo.gif e assets/print.png do ARA 391 (PIL).

Identidade: apólice de seguro antiga impressa — papel amarelado,
borda dupla, serifada, selos e carimbo. Sem gradiente, sem brilho.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

RAIZ = Path(__file__).resolve().parent.parent
W, H = 820, 460
PAPEL = (243, 233, 207)
PAPEL2 = (246, 238, 214)
TINTA = (67, 48, 26)
MARROM = (107, 79, 42)
VERMELHO = (140, 47, 38)
AZUL = (46, 74, 98)
SUAVE = (107, 86, 54)

SERIF = "/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf"
SERIF_B = "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"
SERIF_I = "/usr/share/fonts/truetype/liberation/LiberationSerif-Italic.ttf"
MONO = "/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf"


def fonte(caminho, tamanho):
    return ImageFont.truetype(caminho, tamanho)


def base():
    img = Image.new("RGB", (W, H), PAPEL)
    d = ImageDraw.Draw(img)
    d.rectangle([14, 14, W - 15, H - 15], outline=MARROM, width=2)
    d.rectangle([22, 22, W - 23, H - 23], outline=(169, 141, 95), width=1)
    return img, d


def cabecalho(d):
    d.text((W // 2, 40), "COMPANHIA DE SEGUROS ARA · APÓLICE Nº 391",
           font=fonte(SERIF, 14), fill=VERMELHO, anchor="mm")
    d.text((W // 2, 68), "ARA 391 — Teoria atuarial",
           font=fonte(SERIF_B, 30), fill=TINTA, anchor="mm")
    d.text((W // 2, 94), "O risco, sob carimbo",
           font=fonte(SERIF_I, 16), fill=SUAVE, anchor="mm")
    d.line([60, 112, W - 60, 112], fill=(169, 141, 95), width=1)


def carimbo(img, x, y):
    selo = Image.new("RGBA", (190, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(selo)
    d.rectangle([4, 4, 186, 60], outline=VERMELHO + (255,), width=3)
    d.text((95, 32), "APÓLICE 391", font=fonte(SERIF_B, 21),
           fill=VERMELHO + (255,), anchor="mm")
    selo = selo.rotate(12, expand=True, resample=Image.BICUBIC)
    img.paste(selo, (x, y), selo)


def selo_redondo(d, cx, cy, r, linhas):
    for k in range(0, 360, 8):
        import math
        a1 = math.radians(k)
        a2 = math.radians(k + 4)
        d.line([cx + r * math.cos(a1), cy + r * math.sin(a1),
                cx + r * math.cos(a2), cy + r * math.sin(a2)],
               fill=AZUL, width=2)
    for i, linha in enumerate(linhas):
        d.text((cx, cy - 16 + i * 15), linha, font=fonte(SERIF, 12),
               fill=AZUL, anchor="mm")


LINHAS = [
    "$ ./bin/ara391 demo",
    "CLÁUSULA 1 — Ruína de Cramér-Lundberg",
    "lambda = 2.0 sinistros/ano, sinistro médio 1000.00, theta = 0.20",
    "taxa de prêmio c = (1+theta)*lambda*mu = 2400.00",
    "Coeficiente de ajuste R = 0.000166667",
    "u = 5000   psi(u) = 0.362165   Lundberg = 0.434598",
    "u = 10000  psi(u) = 0.157396   Lundberg = 0.188876",
    "Simulação (5000 trajetórias, semente 391): 0.372800",
    "CLÁUSULA 2 — Tábua Gompertz-Makeham",
    "e_0 = 77.01   e_40 = 38.83   e_65 = 17.53   mediana: 81 anos",
    "CLÁUSULA 3 — Prêmios (equivalência)",
    "Prêmio puro anual = 390.36   comercial = 600.40",
    "Vida inteira: P = 1240.13 por ano",
    "CLÁUSULA 4 — Reservas prospectivas",
    "t=0: 0.00   t=5: 1001.87   t=10: 1669.67   t=20: 0.00",
    "CLÁUSULA 5 — Carteira (Poisson composto)",
    "E[S] = 100000.00   desvio = 20000.00   VaR 99% = 146526.96",
]


def quadro(n_linhas, com_carimbo=False):
    img, d = base()
    cabecalho(d)
    y = 132
    for linha in LINHAS[:n_linhas]:
        cor = VERMELHO if linha.startswith("CLÁUSULA") else TINTA
        f = fonte(SERIF_B, 17) if linha.startswith("CLÁUSULA") \
            else fonte(MONO, 16)
        d.text((58, y), linha, font=f, fill=cor)
        y += 19
    if com_carimbo:
        carimbo(img, 560, 330)
        selo_redondo(d, 120, 392, 40, ["SELO", "ATUARIAL", "391"])
    return img


def fazer_gif():
    quadros = []
    total = 75  # 75 quadros x 200 ms = 15 s
    for i in range(total):
        # revela as linhas na primeira metade, segura no fim
        frac = min(1.0, i / 38.0)
        n = max(1, int(round(frac * len(LINHAS))))
        quadros.append(quadro(n, com_carimbo=i >= 46))
    quadros[0].save(RAIZ / "assets" / "demo.gif", save_all=True,
                    append_images=quadros[1:], duration=200, loop=0)


def fazer_print():
    img, d = base()
    cabecalho(d)
    d.text((58, 128), "Cláusula 1 — Ruína de Cramér-Lundberg",
           font=fonte(SERIF_B, 19), fill=MARROM)
    d.text((58, 154), "psi(5000) = 0,362165 · limite de Lundberg 0,434598 · R = 0,000166667",
           font=fonte(SERIF, 16), fill=TINTA)
    d.text((58, 184), "Cláusula 2 — Tábua de mortalidade Gompertz-Makeham",
           font=fonte(SERIF_B, 19), fill=MARROM)
    # mini-tabela
    cab = ["idade", "q_x", "l_x"]
    linhas = [["30", "0,001049", "98.002,46"], ["40", "0,001923", "96.663,81"],
              ["60", "0,010033", "88.203,42"], ["65", "0,015809", "82.982,94"]]
    x0, y0, larg = 58, 212, [90, 130, 150]
    for j, texto in enumerate(cab):
        x = x0 + sum(larg[:j])
        d.rectangle([x, y0, x + larg[j], y0 + 26], fill=(239, 227, 194),
                    outline=(169, 141, 95))
        d.text((x + larg[j] - 10, y0 + 13), texto, font=fonte(SERIF_B, 15),
               fill=TINTA, anchor="rm")
    for i, linha in enumerate(linhas):
        y = y0 + 26 * (i + 1)
        for j, texto in enumerate(linha):
            x = x0 + sum(larg[:j])
            d.rectangle([x, y, x + larg[j], y + 26], outline=(169, 141, 95))
            d.text((x + larg[j] - 10, y + 13), texto, font=fonte(SERIF, 15),
                   fill=TINTA, anchor="rm")
    d.text((470, 228), "e_0 = 77,01 anos", font=fonte(SERIF, 17), fill=TINTA)
    d.text((470, 256), "e_65 = 17,53 anos", font=fonte(SERIF, 17), fill=TINTA)
    d.text((470, 284), "idade mediana: 81 anos", font=fonte(SERIF, 17), fill=TINTA)
    d.text((58, 356), "Prêmio puro 390,36/ano · reserva em t=10: 1.669,67 · VaR 99%: 146.526,96",
           font=fonte(SERIF, 16), fill=TINTA)
    d.text((58, 384), "Assinado: o atuário de plantão, em Ballerina.",
           font=fonte(SERIF_I, 16), fill=SUAVE)
    carimbo(img, 576, 356)
    selo_redondo(d, 724, 168, 42, ["SELO", "ATUARIAL", "391"])
    img.save(RAIZ / "assets" / "print.png")


if __name__ == "__main__":
    fazer_gif()
    fazer_print()
    print("demo.gif e print.png gerados")
