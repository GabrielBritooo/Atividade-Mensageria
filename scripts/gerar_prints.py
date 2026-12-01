"""Converte as saidas reais em evidencias/*.txt em imagens PNG estilo terminal.

Uso: python scripts/gerar_prints.py   (precisa de: pip install pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

PASTA = Path(__file__).resolve().parent.parent / "evidencias"
FONTES = ["/System/Library/Fonts/Menlo.ttc", "/System/Library/Fonts/Monaco.ttf"]
TAM, PAD, ENTRE = 15, 24, 5
FUNDO, TEXTO, CMD, ERRO, OK = "#1e1e2e", "#cdd6f4", "#89b4fa", "#f38ba8", "#a6e3a1"


def fonte():
    for f in FONTES:
        if Path(f).exists():
            return ImageFont.truetype(f, TAM)
    return ImageFont.load_default()


def cor(linha):
    if linha.startswith("$"):
        return CMD
    if "falhou" in linha:
        return ERRO
    if "guia G-" in linha:
        return OK
    return TEXTO


def render(txt: Path):
    linhas = [f"# {txt.name}", ""] + txt.read_text().rstrip().splitlines()
    f = fonte()
    larg = max(f.getlength(l) for l in linhas) + 2 * PAD
    alt_linha = TAM + ENTRE
    img = Image.new("RGB", (int(larg), PAD * 2 + 28 + alt_linha * len(linhas)), FUNDO)
    d = ImageDraw.Draw(img)
    for i, c in enumerate(["#f38ba8", "#f9e2af", "#a6e3a1"]):  # botoes da janela
        d.ellipse((PAD + i * 20, 14, PAD + i * 20 + 12, 26), fill=c)
    y = PAD + 24
    for l in linhas:
        d.text((PAD, y), l, font=f, fill=cor(l))
        y += alt_linha
    saida = txt.with_suffix(".png")
    img.save(saida)
    print("gerado", saida.name)


for t in sorted(PASTA.glob("*.txt")):
    render(t)
