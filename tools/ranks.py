"""Rank lists for Lightwell/Families.lua from saved Wowhead Forever search pages.

Usage: python tools/ranks.py _research _research/r4 > tools/ranks.txt

Each output line is `Name|id,id,...` (lowest rank first). Sets that Forever lists twice under the
same name (Exorcism) are separate lines `Name#2|...`. The spec spec/families_spec.lua compares
every Families row against this file, so a hand edit of a rank list fails CI until both agree.
The pages are not committed (they are large); the output is.
"""
import glob
import json
import os
import re
import sys

LISTS = ("abilities", "talents")

# IDs the search pages do not give, or give in a way the rule above cannot read (docs/DESIGN-R4.md,
# Spell families). Each entry replaces the generated line for that name.
OVERRIDES = {
    # 20925 is the Classic rank 1; it is not on the Forever search page.
    "Holy Shield": [20925, 20927, 20928, 1239570],
    # Rank 1 has two Forever IDs (Righteous Fury: two IDs, not ranks).
    "Righteous Fury": [407627, 25780],
    # The talent rank sits on the talents list with rank 1 and the trained ranks after it.
    "Seal of Command": [20375, 20915, 20918, 20919, 20920],
}

# Names in the design that have no page of their own in the saved set.
EXTRA = {
    "Summon Warhorse": [13819, 1279399],
    "Summon Charger": [23214],
    "Sanctity Aura": [20218],
    "Blessing of Light": [26650],
}


def rows(path):
    html = open(path, encoding="utf-8").read()
    query = os.path.basename(path)[2:-5].replace("+", " ")
    found = []
    for listed, guid in re.findall(r'template: "spell",\s*id: "([^"]+)".*?getPageData\("([^"]+)"\)', html, re.S):
        match = re.search(r'id="data\.' + re.escape(guid) + r'">(.*?)</script>', html, re.S)
        if not match or listed not in LISTS:
            continue
        for row in json.loads(match.group(1)):
            name = row.get("name", "")
            if name.lower().replace("'", "") != query.lower() or row.get("reqclass") != 2:
                continue
            rank = re.match(r"Rank (\d+)", row.get("rank", "") or "")
            found.append((name, int(rank.group(1)) if rank else 0, int(row["id"])))
    return found


def main(dirs):
    names = {}
    for folder in dirs:
        for path in sorted(glob.glob(folder + "/s_*.html")):
            for name, rank, spell in rows(path):
                names.setdefault(name, {})[spell] = rank
    out = {}
    for name, ids in names.items():
        if name in OVERRIDES:
            continue
        ranked = any(rank > 0 for rank in ids.values())
        sets = {}
        for spell, rank in sorted(ids.items()):
            # Unranked IDs next to ranked ones (Holy Light 1313348 and up, Flash of Light 412020) are not matched.
            if ranked and rank == 0:
                continue
            index = 0
            while rank in sets.setdefault(index, {}):
                index += 1
            sets[index][rank] = spell
        for index, ranks in sorted(sets.items()):
            label = name if index == 0 else "%s#%d" % (name, index + 1)
            out[label] = [ranks[r] for r in sorted(ranks)]
    out.update(OVERRIDES)
    out.update(EXTRA)
    for label in sorted(out):
        print("%s|%s" % (label, ",".join(str(i) for i in out[label])))


if __name__ == "__main__":
    main(sys.argv[1:])
