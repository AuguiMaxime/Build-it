"""Extrait les textes français des scripts (.gd) vers i18n/strings.json (liste triée).
Usage : python3 tools/i18n_extract.py"""
import re, json, glob, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def literals(line):
    """Chaînes "..." d'une ligne (ignore &"..." et ^"..." et les commentaires)."""
    i, n = 0, len(line)
    while i < n:
        ch = line[i]
        if ch == "#":
            return
        if ch == '"':
            prefix = line[i - 1] if i > 0 else ""
            j = i + 1
            buf = []
            while j < n and line[j] != '"':
                if line[j] == "\\" and j + 1 < n:
                    buf.append(line[j:j + 2]); j += 2; continue
                buf.append(line[j]); j += 1
            if prefix not in "&^":
                yield "".join(buf)
            i = j + 1
            continue
        i += 1


def unescape(t):
    return t.replace('\\n', '\n').replace('\\"', '"').replace("\\t", "\t").replace("\\\\", "\\")


def is_text(t):
    if "\\u" in t or not re.search(r"[A-Za-zÀ-ÿ]", t): return False
    if t.startswith(("res://", "user://", "uid://")): return False
    if re.fullmatch(r"[a-z0-9_./:\-]+", t): return False
    if re.fullmatch(r"[0-9a-fA-F]{6,8}", t): return False
    if re.fullmatch(r"[A-Z][a-zA-Z0-9]*[A-Z][a-zA-Z0-9]*", t): return False  # NomsDeNoeuds
    return True


def collect():
    out = set()
    for f in glob.glob(ROOT + "/scripts/**/*.gd", recursive=True):
        if "/scripts/i18n/" in f:
            continue
        for line in open(f, encoding="utf-8"):
            for t in literals(line):
                if is_text(t):
                    out.add(unescape(t))
    return out


if __name__ == "__main__":
    s = sorted(collect())
    os.makedirs(ROOT + "/i18n", exist_ok=True)
    json.dump(s, open(ROOT + "/i18n/strings.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print(len(s))
