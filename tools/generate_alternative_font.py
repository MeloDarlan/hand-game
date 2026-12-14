"""Gera Font_Alternative.ttf a partir do atlas desenhado Font_Alternative.png.

O PNG tem fundo transparente, face branca e contorno preto, apenas A-Z e "!",
em quatro linhas. O TTF usa a face branca de cada glifo como contorno vetorial
(o contorno preto e a sombra ficam a cargo do outline do tema no Godot).

Diferente de um BMFont, o vetor continua nítido no overlay (oversampling 2x) e
durante o scale do hover.

Dependências: pillow, numpy, potracer e fonttools.

Rodar de dentro de D:\\hand-game:
    python tools/generate_alternative_font.py
"""
from pathlib import Path

import numpy as np
import potrace
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "resources" / "font" / "Font_Alternative.png"
OUTPUT = ROOT / "resources" / "font" / "Font_Alternative.ttf"

CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ!"
UNITS_PER_EM = 1024
# 1 px da arte = 8 unidades da fonte; a face mais alta (~112 px) vira ~896.
SCALE = 8
# Espaço lateral de cada glifo, em pixels da arte.
SIDE_BEARING = 16
# Avanço do espaço, em unidades da fonte.
SPACE_ADVANCE = 220
# Altura/descida da linha, em unidades da fonte.
ASCENT = 900
DESCENT = 124


def glyph_cells(alpha: np.ndarray) -> list[tuple[int, int, int, int]]:
    rows = np.where(alpha.any(axis=1))[0]
    bands: list[tuple[int, int]] = []
    start = previous = int(rows[0])
    for row in rows[1:]:
        row = int(row)
        if row > previous + 1:
            bands.append((start, previous))
            start = row
        previous = row
    bands.append((start, previous))

    cells: list[tuple[int, int, int, int]] = []
    for band_top, band_bottom in bands:
        columns = np.where(alpha[band_top:band_bottom + 1].any(axis=0))[0]
        left = previous = int(columns[0])
        for column in columns[1:]:
            column = int(column)
            if column > previous + 1:
                cells.append((left, previous, band_top, band_bottom))
                left = column
            previous = column
        cells.append((left, previous, band_top, band_bottom))
    return cells


def simplify(points: list[tuple[float, float]]) -> list[tuple[float, float]]:
    """Remove pontos duplicados e colineares para enxugar o contorno."""
    if len(points) < 3:
        return points
    changed = True
    while changed and len(points) >= 3:
        changed = False
        kept: list[tuple[float, float]] = []
        count = len(points)
        for index in range(count):
            before = points[index - 1]
            current = points[index]
            after = points[(index + 1) % count]
            if current == before or current == after:
                changed = True
                continue
            cross = (
                (current[0] - before[0]) * (after[1] - before[1])
                - (current[1] - before[1]) * (after[0] - before[0])
            )
            if abs(cross) < 0.5:
                changed = True
                continue
            kept.append(current)
        points = kept
    return points


def contours_from(mask: np.ndarray) -> list[list[tuple[float, float]]]:
    """Traça a face branca do glifo com cantos afiados (sem suavizar o pixel art)."""
    if not mask.any():
        return []
    # O potracer considera o valor booleano invertido como primeiro plano.
    trace = potrace.Bitmap(~mask).trace(
        turdsize=2,
        alphamax=0.0,
        opticurve=False,
        turnpolicy=potrace.POTRACE_TURNPOLICY_MINORITY,
    )
    contours: list[list[tuple[float, float]]] = []
    for curve in trace.curves:
        points: list[tuple[float, float]] = [
            (float(curve.start_point.x), float(curve.start_point.y))
        ]
        for segment in curve.segments:
            if segment.is_corner:
                points.append((float(segment.c.x), float(segment.c.y)))
            points.append((float(segment.end_point.x), float(segment.end_point.y)))
        if len(points) > 1 and points[0] == points[-1]:
            points.pop()
        points = simplify(points)
        if len(points) >= 3:
            contours.append(points)
    return contours


def build_glyph(
    contours: list[list[tuple[float, float]]],
    bbox: tuple[int, int, int, int],
) -> tuple:
    white_left, white_right, white_top, white_bottom = bbox
    face_width = white_right - white_left + 1
    face_height = white_bottom - white_top + 1
    advance = (face_width + SIDE_BEARING * 2) * SCALE

    pen = TTGlyphPen(None)
    for points in contours:
        first = True
        for x, y in points:
            glyph_x = round((x - white_left + SIDE_BEARING) * SCALE)
            # O potracer devolve y para baixo; inverte para a fonte.
            glyph_y = round((white_bottom + 1 - y) * SCALE)
            if first:
                pen.moveTo((glyph_x, glyph_y))
                first = False
            else:
                pen.lineTo((glyph_x, glyph_y))
        pen.closePath()
    return pen.glyph(), advance, face_height * SCALE


def main() -> None:
    image = Image.open(SOURCE).convert("RGBA")
    pixels = np.array(image)
    alpha = pixels[:, :, 3] > 0
    white = (
        (pixels[:, :, 0] > 128)
        & (pixels[:, :, 1] > 128)
        & (pixels[:, :, 2] > 128)
        & alpha
    )

    cells = glyph_cells(alpha)
    if len(cells) != len(CHARS):
        raise SystemExit(
            f"Esperava {len(CHARS)} glifos no atlas, encontrei {len(cells)}."
        )

    glyph_order = [".notdef"]
    glyphs: dict[str, object] = {".notdef": TTGlyphPen(None).glyph()}
    metrics: dict[str, tuple[int, int]] = {".notdef": (SPACE_ADVANCE, 0)}
    cmap: dict[int, str] = {}
    highest_face = 0

    for character, (left, right, top, bottom) in zip(CHARS, cells):
        cell_mask = white[top:bottom + 1, left:right + 1]
        white_rows = np.where(cell_mask.any(axis=1))[0]
        white_columns = np.where(cell_mask.any(axis=0))[0]
        if len(white_rows) == 0 or len(white_columns) == 0:
            raise SystemExit(f"Glifo {character!r} sem face branca.")
        bbox = (
            int(white_columns[0]),
            int(white_columns[-1]),
            int(white_rows[0]),
            int(white_rows[-1]),
        )
        contours = contours_from(cell_mask)
        name = character if character != "!" else "exclam"
        glyph, advance, face_height = build_glyph(contours, bbox)
        glyphs[name] = glyph
        metrics[name] = (advance, 0)
        cmap[ord(character)] = name
        highest_face = max(highest_face, face_height)

    glyph_order.extend(name for name in glyphs if name != ".notdef")
    glyphs["space"] = TTGlyphPen(None).glyph()
    glyph_order.append("space")
    metrics["space"] = (SPACE_ADVANCE, 0)
    cmap[ord(" ")] = "space"

    print(f"Face mais alta: {highest_face} unidades (ascent={ASCENT}).")

    builder = FontBuilder(UNITS_PER_EM, isTTF=True)
    builder.setupGlyphOrder(glyph_order)
    builder.setupCharacterMap(cmap)
    builder.setupGlyf(glyphs)
    builder.setupHorizontalMetrics(metrics)
    builder.setupHorizontalHeader(ascent=ASCENT, descent=-DESCENT, lineGap=0)
    builder.setupNameTable(
        {
            "familyName": "Font Alternative",
            "styleName": "Regular",
            "uniqueFontIdentifier": "Font Alternative Regular",
            "fullName": "Font Alternative Regular",
            "psName": "FontAlternative-Regular",
            "version": "Version 1.000",
        }
    )
    builder.setupOS2(
        sTypoAscender=ASCENT,
        sTypoDescender=-DESCENT,
        sTypoLineGap=0,
        usWinAscent=ASCENT,
        usWinDescent=DESCENT,
        sxHeight=highest_face,
        sCapHeight=highest_face,
    )
    builder.setupPost()
    builder.save(OUTPUT)
    print(f"Fonte gerada em {OUTPUT} ({OUTPUT.stat().st_size} bytes).")


if __name__ == "__main__":
    main()
