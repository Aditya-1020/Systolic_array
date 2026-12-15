"""routed def shapes on one layer, for m4_fix and v1_fix"""
import argparse
import re
from collections import defaultdict
from pathlib import Path

FIXED = None      # power, pins, macros: never extended

ORIENT = {"N": (1, 0, 0, 1), "S": (-1, 0, 0, -1), "E": (0, -1, 1, 0), "W": (0, 1, -1, 0),
          "FN": (-1, 0, 0, 1), "FS": (1, 0, 0, -1), "FE": (0, 1, 1, 0), "FW": (0, -1, -1, 0)}
RECT = r"RECT ([-\d.]+) ([-\d.]+) ([-\d.]+) ([-\d.]+)"


def transform(rect, orient, origin, size=(0, 0)):
    """place a cell rect def-style"""
    a, b, c, d = ORIENT[orient]
    xs = [a * x + b * y for x in (rect[0], rect[2]) for y in (rect[1], rect[3])]
    ys = [c * x + d * y for x in (rect[0], rect[2]) for y in (rect[1], rect[3])]
    w, h = size
    bx = [a * x + b * y for x in (0, w) for y in (0, h)]
    by = [c * x + d * y for x in (0, w) for y in (0, h)]
    dx, dy = origin[0] - min(bx), origin[1] - min(by)
    return (min(xs) + dx, min(ys) + dy, max(xs) + dx, max(ys) + dy)


def read_lefs(paths, dbu, layer):
    """vias, macros and layer widths from the lefs, in dbu"""
    vias, macros, widths = {}, {}, {}
    um = lambda v: round(float(v) * dbu)
    for path in paths:
        text = Path(path).read_text(errors="replace")
        for m in re.finditer(r"^LAYER (\S+)\s*\n(.*?)^END \1", text, re.M | re.S):
            w = re.search(r"^\s*WIDTH ([\d.]+)\s*;", m[2], re.M)
            if w and "ROUTING" in m[2]:
                widths[m[1]] = um(w[1])
        for m in re.finditer(r"^VIA (\S+).*?\n(.*?)^END \1", text, re.M | re.S):
            shapes = defaultdict(list)
            for name, body in re.findall(r"LAYER (\S+) ;(.*?)(?=LAYER|\Z)", m[2], re.S):
                for r in re.findall(RECT, body):
                    shapes[name].append(tuple(um(v) for v in r))
            vias[m[1]] = dict(shapes)
        for m in re.finditer(r"^MACRO (\S+)\s*\n(.*?)^END \1", text, re.M | re.S):
            size = re.search(r"SIZE ([\d.]+) BY ([\d.]+)", m[2])
            parts = re.findall(r"^\s*PIN (\S+)\s*\n(.*?)^\s*END \1", m[2], re.M | re.S)
            parts += [(None, b) for b in re.findall(r"^\s*OBS\s*\n(.*?)^\s*END\b", m[2], re.M | re.S)]
            rects = [(tuple(um(v) for v in r), pin) for pin, part in parts
                     for name, body in re.findall(r"LAYER (\S+) ;(.*?)(?=LAYER|END|\Z)", part, re.S)
                     if name == layer for r in re.findall(RECT, body)]
            if rects and size:
                macros[m[1]] = ((um(size[1]), um(size[2])), rects)
    return vias, macros, widths


def def_vias(text, vias):
    """the def's own VIAS"""
    section = re.search(r"\nVIAS \d+ ;(.*?)\nEND VIAS", text, re.S)
    for m in re.finditer(r"- (\S+)(.*?);", section[1] if section else "", re.S):
        body, shapes = m[2], defaultdict(list)
        for name, *r in re.findall(r"RECT (\S+) \( (-?\d+) (-?\d+) \) \( (-?\d+) (-?\d+) \)", body):
            shapes[name].append(tuple(map(int, r)))
        rule = re.search(r"CUTSIZE (\d+) (\d+).*?LAYERS (\S+) (\S+) (\S+).*?CUTSPACING (\d+) (\d+).*?"
                         r"ENCLOSURE (\d+) (\d+) (\d+) (\d+)", body, re.S)
        if rule:
            cw, ch, bottom, cut, top, sx, sy, bx, by, tx, ty = rule.groups()
            cw, ch, sx, sy, bx, by, tx, ty = map(int, (cw, ch, sx, sy, bx, by, tx, ty))
            rows, cols = map(int, re.search(r"ROWCOL (\d+) (\d+)", body).groups()) if "ROWCOL" in body else (1, 1)
            w, h = cols * cw + (cols - 1) * sx, rows * ch + (rows - 1) * sy
            shapes[bottom].append((-w // 2 - bx, -h // 2 - by, w // 2 + bx, h // 2 + by))
            shapes[top].append((-w // 2 - tx, -h // 2 - ty, w // 2 + tx, h // 2 + ty))
        vias[m[1]] = dict(shapes)


def routing(text, section, vias, widths, layer):
    """[(rect, net)] on layer from NETS and SPECIALNETS"""
    found = re.search(rf"\n{section} \d+ ;(.*?)\nEND {section}", text, re.S)
    special = section == "SPECIALNETS"
    shapes = []
    for block in re.split(r"\n\s*- ", found[1] if found else "")[1:]:
        net = block.split(None, 1)[0]
        tokens = re.findall(r"\(|\)|[^\s()]+", block)
        i, on, width, prev = 0, None, 0, None
        while i < len(tokens):
            t = tokens[i]
            if t in ("ROUTED", "FIXED", "COVER", "SHIELD", "NEW", "NOSHIELD"):
                if t == "SHIELD":
                    i += 1
                on, prev, i = tokens[i + 1], None, i + 2
                width = widths.get(on, 0)
                if special and i < len(tokens) and tokens[i].isdigit():
                    width, i = int(tokens[i]), i + 1
                continue
            if t == "(" and on:
                j = tokens.index(")", i)
                vals = tokens[i + 1:j]
                x = prev[0] if vals[0] == "*" else int(vals[0])
                y = prev[1] if vals[1] == "*" else int(vals[1])
                ext = int(vals[2]) if len(vals) > 2 and vals[2] != "*" else width // 2
                if prev is not None and on == layer:
                    (px, py, pe), half = prev, width // 2
                    if py == y:
                        shapes.append(((min(px, x) - (pe if px < x else ext), y - half,
                                        max(px, x) + (ext if px < x else pe), y + half), net))
                    elif px == x:
                        shapes.append(((x - half, min(py, y) - (pe if py < y else ext),
                                        x + half, max(py, y) + (ext if py < y else pe)), net))
                prev, i = (x, y, ext), j + 1
                continue
            if t == "RECT" and prev is not None:
                j = tokens.index(")", i + 1)
                r = tuple(map(int, tokens[i + 2:j]))
                if on == layer:
                    shapes.append(((prev[0] + r[0], prev[1] + r[1], prev[0] + r[2], prev[1] + r[3]), net))
                i = j + 1
                continue
            if t == "VIRTUAL":
                j = tokens.index(")", i + 1)
                prev, i = (int(tokens[i + 2]), int(tokens[i + 3]), 0), j + 1
                continue
            if t in vias and prev is not None:
                for r in vias[t].get(layer, []):
                    shapes.append(((prev[0] + r[0], prev[1] + r[1], prev[0] + r[2], prev[1] + r[3]), net))
                metals = [name for name in vias[t] if name in widths]
                if on in metals and len(metals) == 2:      # via moves to its other metal
                    on = metals[1 - metals.index(on)]
                    width = widths.get(on, width)
            i += 1
    return shapes


def read_def(path, lefs, layer, pins=False):
    """(dbu, [(rect, owner)]) on layer, pins: cell pins take their net"""
    text = Path(path).read_text()
    dbu = int(re.search(r"UNITS DISTANCE MICRONS (\d+)", text)[1])
    vias, macros, widths = read_lefs(lefs, dbu, layer)
    def_vias(text, vias)
    shapes = routing(text, "NETS", vias, widths, layer)
    shapes += [(r, FIXED) for r, _ in routing(text, "SPECIALNETS", vias, widths, layer)]
    pins = re.search(r"\nPINS \d+ ;(.*?)\nEND PINS", text, re.S)
    for block in re.split(r"\n\s*- ", pins[1] if pins else "")[1:]:
        place = re.search(r"\+ (?:PLACED|FIXED|COVER) \( (-?\d+) (-?\d+) \) (\S+)", block)
        for r in re.findall(rf"LAYER {layer} (?:MASK \d+ )?\( (-?\d+) (-?\d+) \) \( (-?\d+) (-?\d+) \)", block):
            if place:
                shapes.append((transform(tuple(map(int, r)), place[3], (int(place[1]), int(place[2]))), FIXED))
    nets = re.search(r"\nNETS \d+ ;(.*?)\nEND NETS", text, re.S)
    conn = {}
    for block in re.split(r"\n\s*- ", nets[1] if pins and nets else "")[1:]:
        net, head = block.split(None, 1)[0], block.split("+", 1)[0]
        conn.update({inst_pin: net for inst_pin in re.findall(r"\( (\S+) (\S+) \)", head)})
    comps = re.search(r"\nCOMPONENTS \d+ ;(.*?)\nEND COMPONENTS", text, re.S)
    for name, macro, x, y, orient in re.findall(r"- (\S+) (\S+) .*?\+ (?:PLACED|FIXED) \( (-?\d+) (-?\d+) \) (\S+)",
                                                comps[1] if comps else ""):
        if macro in macros:
            size, rects = macros[macro]
            shapes += [(transform(r, orient, (int(x), int(y)), size), conn.get((name, pin), FIXED)) for r, pin in rects]
    return dbu, shapes


class Rows:
    """merged x intervals per y band"""

    def __init__(self, shapes):
        self.bands = defaultdict(list)
        for (x0, y0, x1, y1), owner in shapes:
            self.bands[(y0, y1)].append([x0, x1, owner])
        for band in self.bands:
            self.bands[band] = self.merge(self.bands[band])

    @staticmethod
    def merge(items):
        out = []
        for x0, x1, owner in sorted(items):
            if out and x0 <= out[-1][1]:
                last = out[-1]
                last[1] = max(last[1], x1)
                if last[2] != owner:
                    last[2] = FIXED if FIXED in (last[2], owner) else "?"
            else:
                out.append([x0, x1, owner])
        return out

    def add(self, band, x0, x1, owner):
        self.bands[band] = self.merge(self.bands[band] + [[x0, x1, owner]])

    def near(self, band, reach):
        """bands within reach"""
        return [b for b in self.bands if b != band and max(b[0] - band[1], band[0] - b[1]) < reach]

    def around(self, band, x0, x1):
        """band intervals reaching [x0, x1]"""
        return [i for i in self.bands[band] if i[0] <= x1 and x0 <= i[1]]


def args(doc):
    """DEF LEF... [--tcl OUT]"""
    parser = argparse.ArgumentParser(description=doc)
    parser.add_argument("def_file")
    parser.add_argument("lefs", nargs="+")
    parser.add_argument("--tcl", help="write the patches as wire_patch lines for route_fix.tcl")
    return parser.parse_args()


def write_patches(path, layer, patches):
    """wire_patch lines for route_fix.tcl"""
    with open(path, "w") as out:
        for net, (y0, y1), x0, x1 in patches:
            out.write(f"wire_patch {layer} {{{net}}} {x0} {y0} {x1} {y1}\n")
