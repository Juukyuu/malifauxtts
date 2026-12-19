"""
Clean the map bags inside the Map Collection bag (c217f5) of a TTS save.

Why (found 2026-12-17): some maps were saved while the deployment overlay was on
the board, so the overlay got captured into them.
  - SET_Abandon_Hope holds a full copy of the overlay as a piece (GUID a32ed4).
    Loading it lays a second overlay on the board.
  - SET_Hopscotch's placement data still lists the overlay (b6d707) with no piece.
    Map Manager's trash deletes every listed GUID near the board, so clearing it
    could delete the real overlay.
  - SET_New_Phyrexia lists a GUID with no piece (d12b74).
  - SET_Coastal_Retreat's data has lost its Windows line breaks (\r\n -> \n).

For every map bag this:
  1. removes pieces whose GUID is one of the deployment overlay's (OVERLAY_GUIDS)
  2. removes placement lines ("--<guid>,x,y,z,rx,ry,rz") whose piece isn't in the bag
  3. writes every line break as \r\n, which Map Manager itself writes

Usage (from the malifauxtts-main folder):
    python UtilityScripts/fixMapBags.py <save.json>
        Shows what would change; writes nothing.
    python UtilityScripts/fixMapBags.py <save.json> --apply
        Backs the save up as <save>.json.bak-<date-time>, then rewrites it.
Afterwards LOAD the save in TTS before saving again, or the game still open in
TTS will save the old bags back.
"""
import argparse
import datetime
import json
import re
import shutil
import sys

MAP_COLLECTION_GUID = "c217f5"
# The deployment overlay's four states (Menu Manager's FindDeploymentOverlay).
OVERLAY_GUIDS = {"3550d9", "20bee9", "a32ed4", "b6d707"}
LINE_RE = re.compile(r"^--(\w{6}),")


def clean_bag(bag):
    """Cleans one map bag in place. Returns a list of what changed."""
    changes = []
    name = bag.get("Nickname") or bag.get("GUID")

    kept_pieces = []
    for piece in bag.get("ContainedObjects") or []:
        if piece.get("GUID") in OVERLAY_GUIDS:
            changes.append(f"removed piece {piece['GUID']} ({piece.get('Nickname') or piece.get('Name')}): "
                           "a copy of the deployment overlay")
        else:
            kept_pieces.append(piece)
    bag["ContainedObjects"] = kept_pieces
    piece_guids = {p.get("GUID") for p in kept_pieces}

    script = bag.get("LuaScript") or ""
    kept_lines = []
    for line in re.findall(r"[^\r\n]+", script):
        match = LINE_RE.match(line)
        if match and match.group(1) not in piece_guids:
            changes.append(f"removed placement line for {match.group(1)} (no such piece in the bag)")
        else:
            kept_lines.append(line)
    new_script = "".join(line + "\r\n" for line in kept_lines)
    if new_script != script:
        lone = script.count("\n") - script.count("\r\n")
        if lone:
            changes.append(f"line breaks: {lone} lone \\n turned into \\r\\n")
        bag["LuaScript"] = new_script

    return name, changes


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("save")
    parser.add_argument("--apply", action="store_true", help="back up the save, then rewrite it")
    args = parser.parse_args()

    with open(args.save, encoding="utf-8") as f:
        data = json.load(f)

    collection = next((o for o in data["ObjectStates"] if o.get("GUID") == MAP_COLLECTION_GUID), None)
    if collection is None:
        sys.exit(f"Map Collection bag {MAP_COLLECTION_GUID} not found on the table in {args.save}.")

    any_change = False
    for bag in collection.get("ContainedObjects") or []:
        name, changes = clean_bag(bag)
        print(f"{name}: " + ("no change" if not changes else ""))
        for change in changes:
            print(f"    {change}")
        any_change = any_change or bool(changes)

    if not any_change:
        print("Nothing to change.")
        return
    if not args.apply:
        print("\nDry run: nothing written. Add --apply to back up and rewrite the save.")
        return

    backup = f"{args.save}.bak-{datetime.datetime.now():%Y%m%d-%H%M%S}"
    shutil.copy2(args.save, backup)
    with open(args.save, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    with open(args.save, encoding="utf-8") as f:
        json.load(f)   # make sure it reads back
    print(f"\nWritten. Backup: {backup}")


if __name__ == "__main__":
    main()
