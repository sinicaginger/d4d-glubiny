"""Русские тексты, у которых ещё нет английского (lang/en/*.json).

python3 tools/lang_new.py            — в файлах, которые ты сейчас меняешь
python3 tools/lang_new.py origin/main — во всём, что изменилось с этой ветки
python3 tools/lang_new.py все        — во всей игре (много: сюда попадают и тексты пульта автора, их не переводим)

Выводит готовые строки для словаря: впиши английский и перенеси в любой файл lang/en.
"""
import glob
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUTHOR = re.compile(r"^(scripts/editor/|scripts/ui/(lab_|world_maker|maker_|rock_view|fairy_view|ground_preview)|scripts/dungeon/12d_lab|scripts/common/lang_en|prototypes/|addons/|scenes/level_editor)")
NOT_SHOWN = re.compile(r"@export_|@tool|push_(warning|error)|\bprint|\bassert|class_name|create_from_string|ends_with|\bstem\b|const LETTERS|auto_translate")
CYR = re.compile("[А-Яа-яЁё]")
STR = re.compile(r'"((?:[^"\\]|\\.)*)"', re.S)


def git(*a):
    return subprocess.run(["git", "-c", "core.quotepath=off", *a], cwd=ROOT, capture_output=True, text=True).stdout


def strings(path):
    text = open(os.path.join(ROOT, path), encoding="utf8").read()
    if path.endswith(".gd"):   # комментарии выкидываем, строки с # внутри целы
        text = re.sub(r'("(?:[^"\\\n]|\\.)*")|#[^\n]*', lambda m: m.group(1) or "", text)
    for m in STR.finditer(text):
        line = text[text.rfind("\n", 0, m.start()) + 1:m.end()]
        s = m.group(1).replace("\\n", "\n").replace('\\"', '"').replace("\\t", "\t").strip()
        if CYR.search(s) and not NOT_SHOWN.search(line):
            yield s


def main():
    known = {}
    for f in glob.glob(os.path.join(ROOT, "lang/en/*.json")):
        known.update(json.load(open(f, encoding="utf8")))
    arg = sys.argv[1] if len(sys.argv) > 1 else ""
    if arg == "все":
        files = git("ls-files").split("\n")
    elif arg:
        files = git("diff", "--name-only", arg + "...HEAD").split("\n") + git("diff", "--name-only", "HEAD").split("\n")
    else:
        files = git("diff", "--name-only", "HEAD").split("\n") + git("ls-files", "-o", "--exclude-standard").split("\n")
    old = arg if arg and arg != "все" else "HEAD"
    n = 0
    for f in sorted(set(files)):
        if not f.endswith((".gd", ".tres", ".tscn")) or AUTHOR.match(f) or not os.path.exists(os.path.join(ROOT, f)):
            continue
        was = "" if arg == "все" else git("show", "%s:%s" % (old, f))
        new = [s for s in dict.fromkeys(strings(f)) if s not in known and s.replace("\n", "\\n") not in was and s not in was]
        if new:
            print("# " + f)
            for s in new:
                print("\t%s: \"\"," % json.dumps(s, ensure_ascii=False))
                n += 1
    print("Без английского: %d" % n)


main()
