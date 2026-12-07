#!/usr/bin/env python3
"""Mesure reproductible des finales d'antiennes du chantier Office.

Base lue en READ ONLY (URI mode=ro). Ecrit test/fixtures/finales.tsv :
mode<TAB>finale<TAB>occurrences<TAB>id_gregobase_exemple.

La finale est celle que lit breviarium (lib/breviarium/render/psalmodia.moon,
lastNote) : derniere lettre a-m du corps avant le premier `(::)`, hors
Euouae et hors annotations [...] ; c'est cette lettre qui sert de
differentia dans `gabc_tones`.

Usage : python3 tools/finales.py [base.sqlite] [sortie.tsv]
"""
import collections
import re
import sqlite3
import sys

DEFAULT_DB = "/home/jacques/Musique/Gregorien/gabc/data/export/gregobase-office.sqlite"
DEFAULT_OUT = "test/fixtures/finales.tsv"
MODE_RE = re.compile(r"^\s*mode:\s*([1-8])\b", re.M)


def last_note(gabc):
    body = (gabc or "").split("(::)", 1)[0]
    last = None
    for group in re.findall(r"\(([^()]*)\)", body):
        clean = re.sub(r"\[[^\]]*\]", "", group)
        for letter in re.findall(r"[a-m]", clean):
            last = letter
    return last


def main():
    db_path = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_DB
    out_path = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_OUT
    conn = sqlite3.connect("file:" + db_path + "?mode=ro", uri=True)
    counts = collections.Counter()
    examples = {}
    for chant_id, gabc in conn.execute("select id, gabc from chants"):
        m = MODE_RE.search(gabc or "")
        if not m:
            continue
        final = last_note(gabc)
        if not final:
            continue
        key = (int(m.group(1)), final)
        counts[key] += 1
        examples.setdefault(key, chant_id)
    conn.close()
    with open(out_path, "w", encoding="utf-8") as out:
        for (mode, final), count in sorted(counts.items()):
            out.write(f"{mode}\t{final}\t{count}\t{examples[(mode, final)]}\n")
    print(f"finales: {sum(counts.values())} chants, {len(counts)} paires mode/finale -> {out_path}")


if __name__ == "__main__":
    main()
