"""Makes src/baseMod/ModelCosts.lua (soulstone cost + keywords per model) from The Library.

The Library only exists in the Card Creator save, so Crew Fetcher can't read it in play.
Run this again whenever costs, keywords or model names change in The Library:

    python UtilityScripts/genModelCosts.py "<path to The Library.c78aef.lua>"
"""
import re
import sys
import unicodedata
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "src" / "baseMod" / "ModelCosts.lua"

# Cards whose name in the ALL bag differs from The Library: bag name -> Library name
ALIASES = {
    "Harold Tull, Artillerist": "Howard Tull, Artillerist",
    "Harold Tull, Dead Silent": "Howard Tull, Dead Silent",
    "Doppelganger": "Doppleganger",
}


# Keyword typos in The Library (keywords are written in lowercase, so case never matters)
KEYWORD_FIXES = {"versitile": "versatile"}


def key(name):
    """Same as costKey in CrewFetcher.lua: no accents, punctuation or the word "the",
    lowercase letters and digits only."""
    text = unicodedata.normalize("NFKD", name.lower()).encode("ascii", "ignore").decode()
    text = re.sub(r"[^\w\s]", "", text)
    return "".join(word for word in text.split() if word != "the")


def main(library):
    text = Path(library).read_text(encoding="utf-8")
    costs, no_cost = {}, set()
    for body in re.findall(r"^    \w+=\{\s*\n(.*?)^    \}", text, re.M | re.S):
        fields = dict(re.findall(r'^\s*(\w+)\s*=\s*"?([^";]*)"?;', body, re.M))
        if "health" not in fields:
            continue  # crew cards and upgrades
        name = re.sub(r"\s+\d+$", "", fields["name"].strip())  # "Alp 2" costs the same as "Alp"
        if not fields.get("soulStones", "").isdigit():
            no_cost.add(name)
            continue
        words = [k.strip().lower() for k in fields.get("keywords", "").split(",") if k.strip()]
        keywords = ",".join(KEYWORD_FIXES.get(k, k) for k in words)
        costs.setdefault(key(name), (int(fields["soulStones"]), keywords))
    for bag_name, library_name in ALIASES.items():
        if key(library_name) in costs:
            costs.setdefault(key(bag_name), costs[key(library_name)])
    lines = ["-- Made by UtilityScripts/genModelCosts.py from The Library. Don't edit by hand.", "return {"]
    lines += [f'    ["{k}"] = {{cost = {c}, keywords = "{w}"}},' for k, (c, w) in sorted(costs.items())]
    OUT.write_text("\n".join(lines + ["}", ""]), encoding="utf-8")
    print(f"{len(costs)} models written to {OUT}")
    print("No cost in The Library:", sorted(n for n in no_cost if key(n) not in costs))


if __name__ == "__main__":
    main(sys.argv[1])
