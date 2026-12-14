"""Gera as texturas de curva a partir da arte nova da curva laranja (_1).

- arrow_blue_connection.png: mesma geometria da laranja nova, recolorida.
- arrow_orange_connection_2.png: dobra espelhada (outra mao), recortada.
- arrow_blue_connection_2.png: idem, recolorida.
- arrow_gray_connection_2.png: dobra espelhada da arte cinza (base do tint).

A curva _1 nova tem o bbox em (214, 116) - (485, 424). O recorte de 150x188
pega a dobra + 4 px de braco em cada ponta; os 4 px viram as fatias
esticaveis do NinePatchRect.

Rodar de dentro de D:\\hand-game:
    python tools/generate_curve_textures.py
"""

from pathlib import Path

import numpy as np
from PIL import Image

BASE = Path(__file__).resolve().parent.parent / "resources" / "textures" / "paint_test"
SRC = BASE / "arrow_orange_connection.png"
CROP = (214, 116, 214 + 150, 116 + 188)

# (cor original, cor de destino)
BODY = ((255, 128, 64), (0, 128, 255))
SHADOW = ((255, 96, 16), (0, 100, 199))
HIGHLIGHT = ((255, 255, 255), (255, 255, 255))
ROLES = (BODY, SHADOW, HIGHLIGHT)


def recolor(image: Image.Image) -> Image.Image:
    data = np.array(image.convert("RGBA"))
    rgb = data[:, :, :3].astype(np.int32)
    alpha = data[:, :, 3]
    distances = [
        ((rgb - np.array(source, dtype=np.int32)) ** 2).sum(axis=2)
        for source, _ in ROLES
    ]
    role = np.argmin(np.stack(distances, axis=0), axis=0)

    out = data.copy()
    for index, (_, target) in enumerate(ROLES):
        mask = (role == index) & (alpha > 0)
        out[:, :, :3][mask] = target
    out[alpha == 0] = (0, 0, 0, 0)
    return Image.fromarray(out, "RGBA")


def main() -> None:
    if not SRC.exists():
        raise SystemExit(f"textura base nao encontrada: {SRC}")

    orange = Image.open(SRC).convert("RGBA")

    blue = recolor(orange)
    blue.save(BASE / "arrow_blue_connection.png")

    orange_alt = orange.crop(CROP).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    orange_alt.save(BASE / "arrow_orange_connection_2.png")

    blue_alt = recolor(orange_alt)
    blue_alt.save(BASE / "arrow_blue_connection_2.png")

    generated = (
        "arrow_blue_connection.png, arrow_orange_connection_2.png, "
        "arrow_blue_connection_2.png"
    )

    # A versao cinza e a base do shader de tint; so precisa da dobra espelhada.
    gray_source = BASE / "arrow_gray_connection.png"
    if gray_source.exists():
        gray = Image.open(gray_source).convert("RGBA")
        gray_alt = gray.crop(CROP).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        gray_alt.save(BASE / "arrow_gray_connection_2.png")
        generated += ", arrow_gray_connection_2.png"

    print(f"crop {CROP} -> {orange_alt.size}")
    print(f"geradas: {generated}")


if __name__ == "__main__":
    main()
