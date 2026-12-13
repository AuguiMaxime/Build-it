"""Régénère scripts/i18n/en_data.gd depuis i18n/en.json et liste les textes non traduits.
Usage : python3 tools/i18n_extract.py && python3 tools/i18n_build.py"""
import json, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
d = json.load(open(ROOT + "/i18n/en.json", encoding="utf-8"))
q = lambda s: json.dumps(s, ensure_ascii=False)
lines = ["# Fichier généré à partir de i18n/en.json par tools/i18n_build.py — ne pas modifier à la main.",
         "extends RefCounted", "", "const DATA := {"]
lines += [f"\t{q(k)}: {q(d[k])}," for k in sorted(d)]
lines.append("}")
open(ROOT + "/scripts/i18n/en_data.gd", "w", encoding="utf-8").write("\n".join(lines) + "\n")
strings = json.load(open(ROOT + "/i18n/strings.json", encoding="utf-8"))
todo = [s for s in strings if s not in d]
print(f"{len(d)} traductions · {len(todo)} textes laissés tels quels (noms propres, formats…)")
