"""Guard gameplay GDScript against resizing visible text when its state or length changes.

Run this along with game/tests/typography.gd. Source checks cover the shared API
and draw calls, including pages outside the playable path. They cannot infer a
control's screen bounds, its inherited transform or every custom wrapper.
"""
from collections import Counter
from pathlib import Path
import re

GAME = Path(__file__).resolve().parents[1] / "game"
# Zero-based size arguments. Clamp, count or selection in a colour, title or
# location expression is fine. L.* wants logical pixels, T.* wants final pixels.
SIZES = {
    "T.px": 0, "T.label": 3, "T.button": 5, "T.text": 4,
    "L.label": 6, "L.paragraph": 6, "L.right": 6, "L.button": 8, "L.entry": 8,
    "p._label": 5, "p._paragraph": 5, "p._btn": 7, "p._right": 2,
    "legend": 6, "draw_string": 5, "draw_string_outline": 5,
    "draw_multiline_string": 5, "draw_multiline_string_outline": 5,
    "draw_char": 3, "draw_char_outline": 3, "add_theme_font_size_override": 1,
    "add_theme_font_override": 1, "get_string_size": 3, "get_multiline_string_size": 3,
}
LITERAL = re.compile(
    r'\#[^\n]*|"""(?:\\.|(?!""").)*"""|'
    r"'''(?:\\.|(?!''').)*'''|"
    r'''"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*' ''', re.S | re.X,
)
DELIMITER = re.compile(r"[,()[\]{}]")
CALL = re.compile(r'(?<![\w.])([\w.]+)[ \t]*\(')
FUNCTION = re.compile(r"\bfunc\s+(\w+)\s*\(([^)]*)\)")
FONT_ARG = re.compile(r"\s*(?:px|sz|size_px|font_size|font_px|font\s*:\s*int)\b")
EMPHASIS = {"T.button": 4, "L.button": 6, "p._btn": 5}
ASSIGN = re.compile(r'\b(?:px|sz|font_size|\w+_px)\b\s*(?::\s*\w*)?\s*=(?!=)\s*([^\n;]+)')
STATE = re.compile(
    r"\b(?:_?(?:selected|chosen|on|hovered|hover|active|focused|focus|disabled|blocked|"
    r"picked|highlight|show_ready|current|checked|pressed)|has_focus|is_hovered)\b"
)
FIT = re.compile(r"\.(?:length|size|get_(?:multiline_)?string_size)\s*\(|\b(?:min[if]?|clamp[if]?)\(\s*(?:sz|px|font_size)\b")


def argument(code, start, index):
    """Read one argument without counting commas inside nested expressions."""
    depth = 0
    left = start
    for token in DELIMITER.finditer(code, start):
        ch = token.group()
        if depth == 0 and ch in ",)":
            if index == 0:
                return code[left:token.start()].strip()
            if ch == ")":
                break
            index -= 1
            left = token.end()
        elif ch != ",":
            depth += 1 if ch in "([{" else -1
    return ""


def local_sizes(code):
    """Recognise logical size parameters of a script's own text helpers."""
    local = {}
    for m in FUNCTION.finditer(code):
        for index, param in enumerate(m[2].split(",")):
            if FONT_ARG.match(param):
                local[m[1]] = index
    return local


def review(source, counts):
    # Mask strings and comments without losing the character or line offsets.
    code = LITERAL.sub(lambda m: re.sub(r"[^\n]", " ", m.group()), source)
    local = local_sizes(code)
    expressions = []
    for m in CALL.finditer(code):
        name = m[1]
        index = local.get(name, SIZES.get(name, SIZES.get(name.split(".")[-1])))
        if index is None or code[max(0, m.start() - 5):m.start()] == "func ":
            continue
        if name in EMPHASIS:
            # Accent chooses the family's headline face even with explicit size.
            accent = argument(code, m.end(), EMPHASIS[name])
            if STATE.search(accent):
                expressions.append((m.start(), "accent", accent))
        counts["calls"] += 1
        size = argument(code, m.end(), index)
        if size:
            counts["explicit"] += 1
            expressions.append((m.start(), name, size))
    for m in ASSIGN.finditer(code):
        if not m[1].startswith(("Vector", "Rect")):
            expressions.append((m.start(), "size", m[1]))
    bad_lines = set()
    for pos, name, size in expressions:
        doubled = (name == "T.px" or name.startswith("L.")) and "T.px(" in size
        conditional = re.search(r"\bif\s", size) and (STATE.search(size) or "page in" in size)
        if doubled or name == "accent" or FIT.search(size) or conditional:
            bad_lines.add(code.count("\n", 0, pos) + 1)
    return sorted(bad_lines)


def test_samples():
    source = """\
L.label(p, info("a,)"), 1, 2, 3, 4, 24 if name.length() < 6 else 20)
L.button(p, title, key, 0, 0, 240, false, 56, 26 if on else 20)
var px := T.px(mini(sz, 22)) if T.large and page in ["shop"] else sz
p._label(text, x, y, width, height, T.px(20) if blocked else px)
L.right(p, title, x, y, w, h, T.px(T.BODY))
T.button(parent, name, rect, callback, selected, T.px(T.BODY))
func _text(body:String, px:int):
    _text(caption, 32 if chosen else 25)
var size_px := Vector2(_menu_width(), _menu.size()*48)
L.label(p, "x", x, y, w, h, T.BODY, T.RUST if selected else T.GOLD)
T.label(parent, "T.px(T.px(42))", Rect2(0, 0, 80, 16), T.px(24))
var px := 36 if T.large else 24 # T.px(30 if hovered else 20)
"""
    if review(source, Counter()) != [1, 2, 3, 4, 5, 6, 8]:
        raise RuntimeError("Typography scanner sample mismatch")


def main():
    test_samples()
    counts = Counter()
    for file in sorted(GAME.rglob("*.gd")):
        path = file.relative_to(GAME)
        if path.parts[0] in ("tests", ".godot"):
            continue
        counts["scripts"] += 1
        before = counts["calls"]
        source = file.read_text(encoding="utf-8")
        for line in review(source, counts):
            print(f"game/{path.as_posix()}:{line}: review conditional font size or repeated scaling")
            counts["issues"] += 1
        if before != counts["calls"]:
            counts["text_scripts"] += 1
    print("Typography: {scripts} scripts, {text_scripts} with text APIs, {calls} calls, "
          "{explicit} explicit font/size arguments,".format(**counts), counts["issues"], "issues")
    return int(counts["issues"] != 0)


if __name__ == "__main__":
    raise SystemExit(main())
