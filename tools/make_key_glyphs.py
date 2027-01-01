#!/usr/bin/env python3
"""Draws the mouse and the keys into the game's font: tools/make_key_glyphs.py
Wherever the game writes LMB, RMB or MMB the font shows a mouse with that button dark, and a key's name
with two spaces after it ("E  Open") shows as a little key. Run it on the font as it came; running it
again changes nothing. The licence (OFL) allows this, the name isn't reserved."""
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables as ot
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
import copy
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.recordingPen import DecomposingRecordingPen

FONT = "assets/fonts/Jersey15.ttf"
DOT = 50
KEYS = list("ABCDEFGHIJKLMNOPQRSTUVWXYZ") + ["Shift", "Ctrl", "Space", "Tab", "Enter", "Esc", "Alt"]


def rounded(w, h, r=2):
    cut = {(0, 0), (1, 0), (0, 1)} if r == 2 else {(0, 0)}
    return {(x, y) for x in range(w) for y in range(h)
            if (min(x, w - 1 - x), min(y, h - 1 - y)) not in cut}


def mouse(pressed):
    w, h = 14, 19
    out = rounded(w, h)
    cells = out - {(x + 2, y + 2) for x, y in rounded(w - 4, h - 4, 1)}
    top = range(11, h - 2)                       # where the buttons are, y goes up
    cells |= {(x, 10) for x in range(2, w - 2)}
    if pressed == "M":
        cells |= {(x, y) for x in (6, 7) for y in range(11, 16)}
    else:
        cells |= {(x, y) for x in (6, 7) for y in top}
        cells |= {(x, y) for x in (range(1, 6) if pressed == "L" else range(8, 13)) for y in top if (x, y) in out}
    return cells, w


def inside(contours, x, y):
    turns = 0
    for c in contours:
        for (x0, y0), (x1, y1) in zip(c, c[1:] + c[:1]):
            if (y0 <= y) != (y1 <= y) and x0 + (y - y0) * (x1 - x0) / (y1 - y0) > x:
                turns += 1 if y1 > y0 else -1
    return turns != 0


def letters(font, word):
    glyphs, cmap, at, out = font.getGlyphSet(), font.getBestCmap(), 0, set()
    for ch in word:
        name = cmap[ord(ch)]
        pen = DecomposingRecordingPen(glyphs)
        glyphs[name].draw(pen)
        contours = []
        for op, args in pen.value:
            if op == "moveTo": contours.append([args[0]])
            elif op in ("lineTo", "qCurveTo", "curveTo"): contours[-1].append(args[-1])
        wide = font["hmtx"][name][0]
        for x in range(wide // DOT):
            for y in range(-5, 17):
                if inside(contours, (x + 0.5) * DOT, (y + 0.5) * DOT):
                    out.add((at + x, y))
        at += wide // DOT
    left = min(x for x, y in out); right = max(x for x, y in out)
    return {(x - left, y) for x, y in out}, right - left + 1


def key(font, word):
    ink, wide = letters(font, word)
    w = wide + 6
    return {(x, y) for x, y in rounded(w, 22)} - {(x + 3, y + 4) for x, y in ink}, w


def outline(cells):
    """The edge of the dots as closed lines, the dark always on the right."""
    edges = {}
    for x, y in cells:
        for a, b, out in (((x, y), (x, y + 1), (x - 1, y)), ((x, y + 1), (x + 1, y + 1), (x, y + 1)),
                          ((x + 1, y + 1), (x + 1, y), (x + 1, y)), ((x + 1, y), (x, y), (x, y - 1))):
            if out not in cells:
                edges.setdefault(a, []).append(b)
    while edges:
        start = next(iter(edges)); at = start; line = []; way = None
        while True:
            ways = edges[at]
            to = ways[0] if len(ways) == 1 or way is None else min(ways, key=lambda b: (b[0] - at[0], b[1] - at[1]) != (way[1], -way[0]))
            ways.remove(to)
            if not ways: del edges[at]
            new = (to[0] - at[0], to[1] - at[1])
            if new != way: line.append(at)
            way, at = new, to
            if at == start: break
        yield line


def glyph(cells, low):
    pen = TTGlyphPen(None)
    for line in outline(cells):
        pen.moveTo((line[0][0] * DOT + 50, line[0][1] * DOT + low))
        for x, y in line[1:]: pen.lineTo((x * DOT + 50, y * DOT + low))
        pen.closePath()
    return pen.glyph()


def main():
    font = TTFont(FONT)
    if "mouseL" in font.getGlyphOrder():
        return print("The font has them already.")
    cmap, space = font.getBestCmap(), font.getBestCmap()[32]
    new = {}
    for button in "LRM":
        cells, w = mouse(button)
        new["mouse" + button] = (glyph(cells, -100), w * DOT + 100)
    for word in KEYS:
        cells, w = key(font, word)
        new["key" + word] = (glyph(cells, -200), w * DOT + 100)
    for name, (shape, wide) in new.items():
        font["glyf"][name] = shape
        font["hmtx"][name] = (wide, 50)
    font.setGlyphOrder(font["glyf"].glyphOrder)
    # The spaces are only looked at, never taken into the key: Godot loses letters when a space is part of one.
    name = lambda word: [cmap[ord(c)] for c in word]
    gap = f"{space} {space}"
    abc = "[" + " ".join(name("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz")) + "]"
    one, more = [k for k in KEYS if len(k) == 1], [k for k in KEYS if len(k) > 1]
    first = "[" + " ".join(name("".join(one))) + "]"
    rules = ["lookup ONE {"] + [f"  sub {name(k)[0]} by key{k};" for k in one] + ["} ONE;", "lookup MORE {"]
    rules += [f"  sub {' '.join(name(k))} by key{k};" for k in more] + ["} MORE;", "feature liga {", "lookup MICE {"]
    rules += [f"  sub {' '.join(name(b + 'MB'))} by mouse{b};" for b in "LRM"] + ["} MICE;", "lookup KEYS {"]
    rules += [f"  sub {name(k)[0]}' lookup MORE {' '.join(g + chr(39) for g in name(k)[1:])} {gap};" for k in more]
    rules += [f"  ignore sub {abc} {first}' {gap};", f"  sub {first}' lookup ONE {gap};", "} KEYS;", "} liga;"]
    other = copy.deepcopy(font)
    addOpenTypeFeaturesFromString(other, "\n".join(rules))
    table, mine = font["GSUB"].table, other["GSUB"].table
    base = len(table.LookupList.Lookup)
    def shift(thing):
        if isinstance(thing, list):
            for one_ in thing: shift(one_)
        elif hasattr(thing, "__dict__"):
            if isinstance(thing, ot.SubstLookupRecord): thing.LookupListIndex += base
            else:
                for inner in list(vars(thing).values()): shift(inner)
    for look in mine.LookupList.Lookup:
        for sub in look.SubTable: sub.ensureDecompiled(recurse=True) if hasattr(sub, "ensureDecompiled") else None
        shift(look.SubTable)
        table.LookupList.Lookup.append(look)
    table.LookupList.LookupCount = len(table.LookupList.Lookup)
    record = copy.deepcopy(next(r for r in mine.FeatureList.FeatureRecord if r.FeatureTag == "liga"))
    record.Feature.LookupListIndex = [i + base for i in record.Feature.LookupListIndex]
    table.FeatureList.FeatureRecord.append(record); table.FeatureList.FeatureCount += 1
    at = len(table.FeatureList.FeatureRecord) - 1
    for script in table.ScriptList.ScriptRecord:
        for lang in [script.Script.DefaultLangSys] + [r.LangSys for r in script.Script.LangSysRecord]:
            if lang is not None:
                lang.FeatureIndex.append(at); lang.FeatureCount = len(lang.FeatureIndex)
    font.save(FONT)
    print("Drew %d." % len(new))


main()
