"""
cardStatsToSheet.py - read the stats off Malifaux stat card images and write them to a CSV
you can open in Excel / Google Sheets to fix the `models` tab.

HOW IT WORKS
  card_layout.json says WHERE each stat sits on a card, as a box in fractions of the card's
  width/height (0.0 = left/top edge, 1.0 = right/bottom edge), and HOW to read it:

    "digits"  Cost / Df / Wp / Sp / Sz. The white number in a black circle is cut out and
              compared with saved pictures of each digit (digit_templates/). The closest
              picture wins. Teach it new digits with the `teach` command.
    "track"   Health. Counts the white numbered circles along the bottom of the card.
    "text"    Read with Tesseract OCR (used for "STN: 6"); "regex" picks the number out.

  Cards are compared at 1980x3420, the size of the card images in The Library. PDFs are
  rendered at that size; smaller images are scaled up to it.

USAGE
  python cardStatsToSheet.py grid  card.pdf                 # coordinate grid + trained boxes
  python cardStatsToSheet.py teach card.pdf soulStones=5 df=4 wp=4 sp=6 sz=2
  python cardStatsToSheet.py read  "D:/.../Cards/Outcasts" -o stats.csv --crops crops_out
  python cardStatsToSheet.py check --library "C:/.../The Library.c78aef.lua" -o check.csv

SETUP (once)
  pip install Pillow numpy pypdfium2 pytesseract
  Tesseract OCR for Windows (only for "text" fields): winget install UB-Mannheim.TesseractOCR
"""

import argparse
import csv
import difflib
import json
import re
import shutil
import sys
import urllib.parse
import urllib.request
from pathlib import Path

try:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont, ImageOps
except ImportError:
    sys.exit("Missing packages. Run:  pip install Pillow numpy pypdfium2 pytesseract")

SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_LAYOUT = SCRIPT_DIR / "card_layout.json"
DEFAULT_CACHE = SCRIPT_DIR / ".card_cache"
TEMPLATE_DIR = SCRIPT_DIR / "digit_templates"
ALIASES_FILE = SCRIPT_DIR / "card_aliases.json"   # library name -> renamed card's name
IMAGE_EXTS = {".webp", ".png", ".jpg", ".jpeg", ".pdf"}
CARD_SIZE = (1980, 3420)          # every card is brought to this size before reading
GLYPH_SIZE = (32, 48)             # every digit picture is shrunk to this before comparing
# Characters that can't be folder names on Windows (or are clearer spelled out).
FOLDER_TO_CHAR = {"dash": "-", "plus": "+"}
CHAR_TO_FOLDER = {v: k for k, v in FOLDER_TO_CHAR.items()}

# Stat columns in the same order as the sheet's `models` tab (E..K).
STAT_FIELDS = ["soulStones", "health", "df", "wp", "sp", "sz", "stn"]


# ---------------------------------------------------------------- layout

def load_layout(path):
    with open(path, encoding="utf-8") as f:
        layout = json.load(f)
    # Keys starting with "_" are comments; fields without a box are not trained yet.
    fields = {k: v for k, v in layout["fields"].items() if not k.startswith("_")}
    trained = {k: v for k, v in fields.items() if v.get("box")}
    return layout, trained


# ---------------------------------------------------------------- loading images

def download(url, cache_dir):
    """Download url into cache_dir once; later runs reuse the file."""
    cache_dir.mkdir(parents=True, exist_ok=True)
    name = urllib.parse.unquote(url.rstrip("/").split("/")[-1]) or "card"
    target = cache_dir / re.sub(r'[<>:"/\\|?*]', "_", name)
    if not target.exists():
        req = urllib.request.Request(url, headers={"User-Agent": "card-stat-reader"})
        with urllib.request.urlopen(req, timeout=60) as resp, open(target, "wb") as out:
            shutil.copyfileobj(resp, out)
    return target


def expand_inputs(inputs, cache_dir, exts=IMAGE_EXTS, exclude=(), recursive=False):
    """Turn files / folders / URLs into a list of local card files."""
    paths = []
    for item in inputs:
        if item.startswith(("http://", "https://")):
            paths.append(download(item, cache_dir))
            continue
        p = Path(item)
        if p.is_dir():
            found = p.rglob("*") if recursive else p.iterdir()
            paths += sorted(q for q in found if q.is_file() and q.suffix.lower() in exts
                            and not any(x.lower() in str(q).lower() for x in exclude))
        elif p.exists():
            paths.append(p)
        else:
            print(f"  ! not found: {item}")
    return paths


def open_card(path):
    """Open a card image or the first page of a PDF, as RGB at CARD_SIZE."""
    path = Path(path)
    if path.suffix.lower() == ".pdf":
        try:
            import pypdfium2 as pdfium
        except ImportError:
            sys.exit("pypdfium2 is missing. Run:  pip install pypdfium2")
        page = pdfium.PdfDocument(str(path))[0]
        img = page.render(scale=CARD_SIZE[0] / page.get_size()[0]).to_pil()
    else:
        img = Image.open(path)
    img = img.convert("RGB")
    if img.size != CARD_SIZE:
        img = img.resize(CARD_SIZE, Image.LANCZOS)
    return img


def crop_field(img, box):
    """box = [left, top, right, bottom] as fractions of the card size."""
    w, h = img.size
    l, t, r, b = box
    return img.crop((round(l * w), round(t * h), round(r * w), round(b * h)))


def white_mask(rgb_array, min_bright=190, max_tint=45):
    """True where a pixel is white: bright and nearly grey (not the yellow trim)."""
    a = rgb_array.astype(int)
    return (a.min(axis=2) > min_bright) & (a.max(axis=2) - a.min(axis=2) < max_tint)


def column_runs(cols):
    """[(start, end), ...] for each run of True values in a 1-D array."""
    runs, start = [], None
    for x, v in enumerate(list(cols) + [False]):
        if v and start is None:
            start = x
        elif not v and start is not None:
            runs.append((start, x))
            start = None
    return runs


# ---------------------------------------------------------------- "digits" fields

def extract_glyphs(img, spec):
    """Cut the white characters out of a stat circle, left to right, as small 0/1 arrays."""
    a = np.asarray(crop_field(img, spec["box"]))
    mask = white_mask(a)
    h, w = mask.shape
    # Ignore the corners of the box: only look inside the ellipse that fits in it,
    # so the card background around the circle can't be mistaken for a digit.
    yy, xx = np.mgrid[0:h, 0:w]
    mask &= ((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2 <= 1
    glyphs = []
    for x0, x1 in column_runs(mask.sum(axis=0) >= 2):
        if x1 - x0 < w * 0.04:           # a speck, not a character
            continue
        part = mask[:, x0:x1]
        rows = np.where(part.any(axis=1))[0]
        part = part[rows[0]:rows[-1] + 1]
        aspect = part.shape[1] / part.shape[0]
        small = Image.fromarray((part * 255).astype(np.uint8)).resize(GLYPH_SIZE, Image.BILINEAR)
        glyphs.append((np.asarray(small) / 255.0, aspect))
    return glyphs


def load_templates():
    """digit_templates/<char>/*.png  ->  [(char, array, aspect), ...]"""
    templates = []
    if TEMPLATE_DIR.exists():
        for folder in TEMPLATE_DIR.iterdir():
            char = FOLDER_TO_CHAR.get(folder.name, folder.name)
            for f in folder.glob("*.png"):
                img = Image.open(f)
                aspect = float(img.info.get("aspect", 1.0))
                templates.append((char, np.asarray(img.convert("L")) / 255.0, aspect))
    return templates


def match_glyph(glyph, templates):
    """Return (best character, distance). Distance 0 = identical, ~0.5 = nothing alike."""
    arr, aspect = glyph
    best = (None, 9.9)
    for char, t_arr, t_aspect in templates:
        d = np.abs(arr - t_arr).mean() + 0.3 * abs(aspect - t_aspect)
        if d < best[1]:
            best = (char, d)
    return best


def read_digits(img, spec, templates):
    glyphs = extract_glyphs(img, spec)
    if not glyphs:
        return None, 0.0
    chars, worst = "", 0.0
    for g in glyphs:
        char, dist = match_glyph(g, templates)
        chars += char or "?"
        worst = max(worst, dist)
    if chars == "-":
        return "-", worst
    chars = chars.replace("+", "")  # "5+" (Lazarus's Wp): the plus is an icon, the stat is 5
    return (int(chars) if chars.isdigit() else chars), worst


# ---------------------------------------------------------------- "track" fields (health)

def read_track(img, spec):
    """Count the white health circles.

    A circle is a run of white columns about one circle wide. The circles are evenly
    spaced, so the answer is the longest chain of circles one `pitch` apart; a stray
    white patch of the right width elsewhere on the strip isn't part of the chain.
    """
    mask = white_mask(np.asarray(crop_field(img, spec["box"])))
    w = img.size[0]
    lo, hi = spec.get("circle_width", [0.035, 0.065])
    pitch = spec.get("pitch", 0.0626) * w      # distance from one circle to the next
    starts = [x0 for x0, x1 in column_runs(mask.sum(axis=0) >= 2) if lo * w <= x1 - x0 <= hi * w]
    best = chain = 0
    for i, x in enumerate(starts):
        chain = chain + 1 if i and abs(x - starts[i - 1] - pitch) < 0.1 * pitch else 1
        best = max(best, chain)
    return best, 0.0


# ---------------------------------------------------------------- "text" fields (Tesseract)

_tess = None


def tesseract():
    global _tess
    if _tess is None:
        try:
            import pytesseract
        except ImportError:
            sys.exit("pytesseract is missing. Run:  pip install pytesseract")
        for c in [shutil.which("tesseract"), r"C:\Program Files\Tesseract-OCR\tesseract.exe",
                  r"C:\Program Files (x86)\Tesseract-OCR\tesseract.exe"]:
            if c and Path(c).exists():
                pytesseract.pytesseract.tesseract_cmd = c
                _tess = pytesseract
                break
        else:
            sys.exit("Tesseract OCR not found: winget install UB-Mannheim.TesseractOCR")
    return _tess


def read_text(img, spec):
    g = ImageOps.autocontrast(ImageOps.grayscale(crop_field(img, spec["box"])))
    if spec.get("invert"):  # light text on a dark background -> dark on light
        g = ImageOps.invert(g)
    g = ImageOps.expand(g, border=40, fill=255)  # OCR needs a margin around the text
    text = " ".join(tesseract().image_to_string(g, config="--psm 7").split())
    if spec.get("regex"):
        m = re.search(spec["regex"], text, re.I)
        return (int(m.group(1)) if m and m.group(1).isdigit() else None), 0.0
    return text, 0.0


# ---------------------------------------------------------------- one card

def read_card(path, trained, templates, crops_dir=None):
    """Returns ({field: value}, [fields that need a human look])."""
    img = open_card(path)
    values, unsure = {}, []
    for field, spec in trained.items():
        kind = spec.get("type", "digits")
        if kind == "digits":
            values[field], dist = read_digits(img, spec, templates)
            if dist > spec.get("max_distance", 0.12):
                unsure.append(field)
        elif kind == "track":
            values[field], _ = read_track(img, spec)
        else:
            values[field], _ = read_text(img, spec)
        if crops_dir:  # save each box so a wrong value can be checked by eye
            crops_dir.mkdir(parents=True, exist_ok=True)
            crop_field(img, spec["box"]).save(crops_dir / f"{Path(path).stem}__{field}.png")
    return values, unsure


# ---------------------------------------------------------------- The Library

def parse_library(path):
    """Read `local modelLibrary={ Key={ field=value; ... }, ... }` into {key: {field: value}}."""
    text = Path(path).read_text(encoding="utf-8")
    start = text.find("modelLibrary")
    end = text.find("local ", start + 1)  # the next table starts with `local `
    block = text[start:end if end != -1 else None]
    models = {}
    for m in re.finditer(r"^\s{4}(\w+)=\{(.*?)^\s{4}\},", block, re.S | re.M):
        fields = {}
        for f in re.finditer(r'(\w+)=("(?:[^"\\]|\\.)*"|[^;]*);', m.group(2)):
            raw = f.group(2).strip()
            fields[f.group(1)] = raw[1:-1] if raw.startswith('"') else raw
        models[m.group(1)] = fields
    return models


# ---------------------------------------------------------------- commands

def cmd_grid(args):
    """Draw a 5% grid plus any trained boxes, so we can work out box coordinates."""
    _, trained = load_layout(args.layout)
    for path in expand_inputs(args.inputs, args.cache):
        img = open_card(path)
        w, h = img.size
        draw = ImageDraw.Draw(img)
        font = ImageFont.load_default(size=max(14, w // 40))  # readable on big cards
        for i in range(1, 20):
            x, y = w * i / 20, h * i / 20
            colour = (255, 0, 0) if i % 2 == 0 else (255, 160, 160)
            draw.line([(x, 0), (x, h)], fill=colour, width=2)
            draw.line([(0, y), (w, y)], fill=colour, width=2)
            if i % 2 == 0:
                draw.text((x + 4, 4), f"{i * 5}", fill=(255, 0, 0), font=font)
                draw.text((4, y + 4), f"{i * 5}", fill=(255, 0, 0), font=font)
        for field, spec in trained.items():
            l, t, r, b = spec["box"]
            draw.rectangle([l * w, t * h, r * w, b * h], outline=(0, 220, 0), width=4)
            draw.text((l * w + 4, b * h + 4), field, fill=(0, 220, 0), font=font)
        out = Path(args.out_dir or path.parent) / f"{path.stem}__grid.png"
        img.save(out)
        print(f"{path.name} -> {out}")


def cmd_teach(args):
    """Save the digits of known stats as templates: teach card.pdf df=5 sp=6 ..."""
    _, trained = load_layout(args.layout)
    img = open_card(expand_inputs([args.card], args.cache)[0])
    TEMPLATE_DIR.mkdir(exist_ok=True)
    for pair in args.values:
        field, _, value = pair.partition("=")
        spec = trained.get(field)
        if not spec or spec.get("type", "digits") != "digits":
            print(f"  ! {field}: not a trained digits field, skipped")
            continue
        glyphs = extract_glyphs(img, spec)
        if len(glyphs) != len(value):
            print(f"  ! {field}: found {len(glyphs)} characters but '{value}' has {len(value)}, skipped")
            continue
        for i, ((arr, aspect), char) in enumerate(zip(glyphs, value)):
            folder = TEMPLATE_DIR / CHAR_TO_FOLDER.get(char, char)
            folder.mkdir(exist_ok=True)
            out = folder / f"{Path(args.card).stem[:60]}_{field}_{i}.png"
            from PIL import PngImagePlugin
            meta = PngImagePlugin.PngInfo()
            meta.add_text("aspect", f"{aspect:.4f}")  # width/height, kept with the picture
            Image.fromarray((arr * 255).astype(np.uint8)).save(out, pnginfo=meta)
        print(f"  {field}={value}: saved")


def needs_templates(trained):
    templates = load_templates()
    if any(s.get("type", "digits") == "digits" for s in trained.values()) and not templates:
        sys.exit("No digit templates yet. Teach some with the `teach` command first.")
    return templates


def cmd_read(args):
    _, trained = load_layout(args.layout)
    templates = needs_templates(trained)
    columns = ["file"] + [f for f in STAT_FIELDS if f in trained] + ["check_by_eye"]
    rows = []
    paths = expand_inputs(args.inputs, args.cache, exclude=args.exclude, recursive=args.recursive)
    for i, path in enumerate(paths, 1):
        try:
            values, unsure = read_card(path, trained, templates, args.crops)
        except Exception as e:  # one bad file shouldn't stop the run
            rows.append({"file": path.name, "check_by_eye": f"ERROR: {e}"})
            print(f"[{i}/{len(paths)}] {path.name}: ERROR {e}")
            continue
        rows.append({"file": path.name, **values, "check_by_eye": " ".join(unsure)})
        print(f"[{i}/{len(paths)}] {path.name}: {values}" + (f"  unsure: {unsure}" if unsure else ""))
    write_csv(args.out, columns, rows)


# ---------------------------------------------------------------- matching local PDFs to The Library

def squash(text):
    """Lowercase letters and digits only: "Good Ol' Boy" -> "goodolboy", "K.O.T.O." -> "koto"."""
    return re.sub(r"[^a-z0-9]", "", text.lower().replace("&", "and"))


def index_card_folder(folder):
    """Map every possible name ending of each stat card file to the files it could be.

    "M4E_Stat_Big_Hat_Bayou_Gremlin_C_Errata_9.2026.pdf" gives the words
    [big, hat, bayou, gremlin] and variant "C", and is filed under "gremlin",
    "bayougremlin", "hatbayougremlin" and "bighatbayougremlin". A library name is then
    found by looking up its squashed form, so it doesn't matter which words are keywords.
    """
    index = {}
    files = sorted(Path(folder).rglob("M4E_Stat_*.pdf"))
    for f in files:
        stem = re.sub(r"[_ ]Errata.*$", "", f.stem, flags=re.I)[len("M4E_Stat_"):]
        variant = ""
        m = re.search(r"[_-]([A-Z])$", stem)   # _A or -A
        if m:
            stem, variant = stem[:-2], m.group(1)
        words = [squash(w) for w in re.split(r"[_\s]+", stem) if squash(w)]
        for k in range(1, len(words) + 1):
            # The whole squashed name rides along, to tell different models apart.
            index.setdefault("".join(words[-k:]), []).append((f, variant, "".join(words)))
    return index, files


def lookup(name, index, fuzzy):
    """Exact squashed name, then without a leading "The"; with fuzzy, the closest
    spelling (catches typos like Doppleganger / Doppelganger). Returns (candidates, how)."""
    key = squash(name)
    if key in index:
        return index[key], "exact"
    if key.startswith("the") and key[3:] in index:
        return index[key[3:]], "without 'The'"
    if fuzzy:
        close = difflib.get_close_matches(key, index.keys(), n=1, cutoff=0.88)
        if close:
            return index[close[0]], "similar spelling"
        # "Rami" -> "Rami LaCroix": the name starts a card's name, and only one model's.
        starts = [k for k in index if k.startswith(key)] if len(key) >= 4 else []
        if len({full for k in starts for _, _, full in index[k]}) == 1:
            return index[min(starts, key=len)], "start of card name"
    return None, ""


def find_card(name, index, keywords=""):
    """Pick the PDF for a library name. "Abomination 2" is copy 2, i.e. variant B.
    Returns (path, how it was matched, every file with that name) or (None, "", []).
    "Every file" includes copies of the same card filed under another keyword folder."""
    m = re.match(r"^(.*?)\s+(\d+)$", name)   # "Abomination 2" -> ("Abomination", 2)
    candidates = None
    for fuzzy in (False, True):                # exact spellings first, then close ones
        # Exact: try the full name first ("Agent 46" is a name, not copy 46).
        # Fuzzy: strip the copy number first, so "Bookkeeper 2" still gets variant B.
        tries = [(name, 1)] + ([(m.group(1), int(m.group(2)))] if m else [])
        if fuzzy:
            tries.reverse()
        for try_name, copy in tries:
            candidates, how = lookup(try_name, index, fuzzy)
            if candidates:
                break
        if candidates:
            break
    if not candidates:
        return None, "", []
    wanted = chr(ord("A") + copy - 1)
    # "Rifleman" also ends "Catalan_Rifleman": prefer files that carry the model's keyword.
    kws = [squash(k) for k in str(keywords).split(",") if squash(k)]

    def preference(c):
        f, variant, full = c
        return (not any(k in full for k in kws),       # the model's own keyword first
                variant not in (wanted, ""),          # then the right variant
                "errata" not in f.name.lower(),        # newest (errata) version first
                variant)                               # otherwise A before B ...
    return sorted(candidates, key=preference)[0][0], how, [c[0] for c in candidates]


def cmd_check(args):
    _, trained = load_layout(args.layout)
    templates = needs_templates(trained)
    library = parse_library(args.library)
    keys = [k for k in library if not args.only or args.only.lower() in k.lower()]
    if args.limit:
        keys = keys[: args.limit]
    index, all_files = index_card_folder(args.cards) if args.cards else ({}, [])
    aliases = {}
    if ALIASES_FILE.exists():
        aliases = json.loads(ALIASES_FILE.read_text(encoding="utf-8"))
    used_files = set()
    stats = [f for f in STAT_FIELDS if f in trained]
    columns = (["key", "name"] + stats + [f"lib_{s}" for s in stats]
               + ["mismatches", "check_by_eye", "card", "matched_by"])
    rows = []
    for i, key in enumerate(keys, 1):
        entry = library[key]
        if args.cards:  # your own PDFs, matched by name
            name = entry.get("name", key)
            card, how, same_name = find_card(aliases.get(name, name), index,
                                             entry.get("keywords", ""))
            if name in aliases:
                how = "alias"
            if card is None:
                rows.append({"key": key, "name": entry.get("name", ""),
                             "mismatches": "NO CARD FILE FOUND"})
                print(f"[{i}/{len(keys)}] {key}: no card file found")
                continue
            used_files.update(same_name)
            source = str(card.relative_to(args.cards))
        else:           # the card image linked in The Library
            source = entry.get("cardFrontImage", "")
        row = {"key": key, "name": entry.get("name", ""), "card": source,
               "matched_by": how if args.cards else "url"}
        try:
            path = card if args.cards else download(source, args.cache)
            values, unsure = read_card(path, trained, templates, args.crops)
        except Exception as e:  # a bad URL shouldn't stop the whole run
            row["mismatches"] = f"ERROR: {e}"
            rows.append(row)
            print(f"[{i}/{len(keys)}] {key}: ERROR {e}")
            continue
        diffs = []
        for s in stats:
            card_value = values.get(s)
            if card_value == "-":  # a dash on the card, e.g. a Master's cost
                card_value = trained[s].get("dash_value", "")
            card_value = "" if card_value is None else str(card_value)
            lib_value = str(entry.get(s, "")).strip()
            if lib_value == "nil":
                lib_value = ""
            row[s], row[f"lib_{s}"] = card_value, lib_value
            if card_value != lib_value:
                diffs.append(f"{s} {lib_value or 'blank'}->{card_value or 'blank'}")
        row["mismatches"] = "; ".join(diffs)
        row["check_by_eye"] = " ".join(unsure)
        rows.append(row)
        print(f"[{i}/{len(keys)}] {key}: {row['mismatches'] or 'ok'}")
    if args.mismatches_only:
        rows = [r for r in rows if r.get("mismatches") or r.get("check_by_eye")
                or r.get("matched_by") not in (None, "exact", "url")]
    write_csv(args.out, columns, rows)
    if args.cards and not args.only and not args.limit:
        # Stat cards no library entry used: models that may be missing from The Library.
        # A/B/C copies of a model that was matched count as used.
        unused = [f for f in all_files if f not in used_files]
        out = Path(args.out).with_name(Path(args.out).stem + "_cards_not_in_library.csv")
        write_csv(out, ["card"], [{"card": str(f.relative_to(args.cards))} for f in unused])


def write_csv(out, columns, rows):
    # utf-8-sig adds a BOM so Excel opens accented names correctly.
    with open(out, "w", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(f, fieldnames=columns, extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)
    print(f"\nWrote {len(rows)} rows to {out}")


def main():
    p = argparse.ArgumentParser(description="Read Malifaux stat cards into a CSV.")
    p.add_argument("--layout", type=Path, default=DEFAULT_LAYOUT, help="card layout JSON")
    p.add_argument("--cache", type=Path, default=DEFAULT_CACHE, help="folder for downloaded cards")
    sub = p.add_subparsers(dest="command", required=True)

    g = sub.add_parser("grid", help="draw a coordinate grid on card images (for training)")
    g.add_argument("inputs", nargs="+", help="card files, folders or URLs")
    g.add_argument("--out-dir", help="where to save the grid images (default: next to the card)")
    g.set_defaults(func=cmd_grid)

    t = sub.add_parser("teach", help="save a card's digits as templates: teach card df=5 sp=6")
    t.add_argument("card", help="card file or URL")
    t.add_argument("values", nargs="+", help="field=value pairs, e.g. soulStones=10 df=5")
    t.set_defaults(func=cmd_teach)

    r = sub.add_parser("read", help="read card files into a CSV")
    r.add_argument("inputs", nargs="+", help="card files, folders or URLs")
    r.add_argument("-o", "--out", default="card_stats.csv")
    r.add_argument("-r", "--recursive", action="store_true", help="look in subfolders too")
    r.add_argument("--exclude", nargs="*", default=["_Crew_", "_Upgrade_", "\\Split\\", "\\PNG\\"],
                   help="skip paths containing any of these (default: crew and upgrade "
                        "cards, PNG copies of the PDFs)")
    r.add_argument("--crops", type=Path, help="save each box here, to check by eye")
    r.set_defaults(func=cmd_read)

    c = sub.add_parser("check", help="compare The Library's stats to its card images")
    c.add_argument("--library", required=True, help="path to The Library .lua file")
    c.add_argument("--cards", type=Path,
                   help="folder of your own card PDFs to check against (default: download "
                        "the card image linked in The Library)")
    c.add_argument("-o", "--out", default="card_check.csv")
    c.add_argument("--only", help="only library keys containing this text")
    c.add_argument("--limit", type=int, help="stop after this many models")
    c.add_argument("--mismatches-only", action="store_true", help="leave matching models out")
    c.add_argument("--crops", type=Path, help="save each box here, to check by eye")
    c.set_defaults(func=cmd_check)

    args = p.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
