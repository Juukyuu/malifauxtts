"""
Copy modules from src/ into every object script inside a TTS save, bags included.

Why: VS Code's Save & Play only updates objects that are out on the table.
An object inside a bag keeps the bundled copy of its script from when it was
last saved, so it runs old code when it is taken out. This rewrites those
bundled copies with the current files in src/.

Usage (from the malifauxtts-main folder):
    python UtilityScripts/updateSaveModules.py <save.json> components/BaseMarker
        Shows what would change; writes nothing.
    python UtilityScripts/updateSaveModules.py <save.json> components/BaseMarker --apply
        Backs the save up as <save>.json.bak-<date-time>, then rewrites it.

Several module names can be given. Afterwards, LOAD the save in TTS before
saving again, or the game still open in TTS will save its old copies back.

How: only the script text inside the file is changed. Each changed script is
found in the raw file by its JSON-escaped text and swapped, so the rest of the
save (numbers, spacing) stays exactly as TTS wrote it. The result is checked
by reading it back as JSON.
"""
import argparse
import datetime
import json
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC_DIR = os.path.join(HERE, "..", "src")

# Same wrapper that compareSaveToSrc.ps1 reads.
def bundle_regex(module):
    return re.compile(
        r'(__bundle_register\("' + re.escape(module) +
        r'", function\(require, _LOADED, __bundle_register, __bundle_modules\)\n)'
        r'(.*?)'
        r'(\nend\)\n(?=__bundle_register\(|return __bundle_require))',
        re.S,
    )


def walk(objects, path=""):
    """Every object in the save, including ones inside bags, states and attachments."""
    for obj in objects or []:
        name = f"{path}/{obj.get('Nickname') or obj.get('Name')}[{obj.get('GUID')}]"
        yield name, obj
        yield from walk(obj.get("ContainedObjects"), name)
        yield from walk(obj.get("ChildObjects"), name)
        for state in (obj.get("States") or {}).values():
            yield from walk([state], name)


def escaped(text):
    """The text as it appears between the quotes in the save file."""
    return json.dumps(text, ensure_ascii=False)[1:-1]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("save")
    parser.add_argument("modules", nargs="+", help="module names, e.g. components/BaseMarker")
    parser.add_argument("--apply", action="store_true", help="write the changes (default: only report)")
    args = parser.parse_args()

    # newline="" keeps the file's own line endings; a BOM, if any, is kept aside.
    raw = open(args.save, encoding="utf-8", newline="").read()
    bom = "﻿" if raw.startswith("﻿") else ""
    raw = raw[len(bom):]
    data = json.loads(raw)

    new_bodies = {}
    for module in args.modules:
        path = os.path.join(SRC_DIR, module + ".lua")
        if not os.path.exists(path):
            sys.exit(f"Not found in src: {path}")
        new_bodies[module] = open(path, encoding="utf-8", newline="").read()

    replacements = {}          # old script -> new script
    counts = {m: [0, 0] for m in args.modules}   # module -> [updated, already current]
    for name, obj in walk(data.get("ObjectStates")):
        old = obj.get("LuaScript") or ""
        new = old
        for module, body in new_bodies.items():
            rx = bundle_regex(module)
            for m in rx.finditer(new):
                if m.group(2) == body:
                    counts[module][1] += 1
                else:
                    counts[module][0] += 1
            new = rx.sub(lambda m: m.group(1) + body + m.group(3), new)
        if new != old:
            replacements[old] = new

    for module, (updated, current) in counts.items():
        print(f"{module}: {updated} object(s) to update, {current} already current")

    if not replacements:
        print("Nothing to change.")
        return

    # Swap each changed script in the raw text.
    for old, new in replacements.items():
        old_esc = escaped(old)
        if old_esc not in raw:
            sys.exit("Could not find a script in the raw file (unexpected escaping). Nothing written.")
        raw = raw.replace(old_esc, escaped(new))

    json.loads(raw)  # must still be valid JSON

    if not args.apply:
        print("Dry run: nothing written. Add --apply to write.")
        return

    backup = args.save + ".bak-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    shutil.copy2(args.save, backup)
    with open(args.save, "w", encoding="utf-8", newline="") as f:
        f.write(bom + raw)
    print(f"Updated {args.save}\nBackup: {backup}")


if __name__ == "__main__":
    main()
