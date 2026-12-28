#!/usr/bin/env python3
"""Hygiene check for the repo: no secrets, no binary assets, English player messages."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BAD_EXT = {".mdl", ".wav", ".mp3", ".spr", ".bsp", ".amxx", ".dll", ".so"}
BAD_FILES = {"users.ini", "server.cfg"}
SECRET = re.compile(r"(rcon_password|amx_password_field|sv_password)\s+\"?[^\s\"]+", re.I)
MSG = re.compile(r'(client_print|client_print_color|zp_colored_print)\s*\([^;]*?"([^"]*)"')
NON_ASCII = re.compile(r"[^\x00-\x7f]")


def main() -> int:
    problems = []
    for p in ROOT.rglob("*"):
        if not p.is_file() or ".git" in p.parts:
            continue
        rel = p.relative_to(ROOT)
        if p.suffix.lower() in BAD_EXT or p.name in BAD_FILES:
            problems.append(f"{rel}: must not be committed")
            continue
        if p.suffix.lower() in {".sma", ".inc", ".cfg", ".ini", ".md", ".txt"}:
            text = p.read_text(encoding="utf-8", errors="replace")
            if SECRET.search(text):
                problems.append(f"{rel}: looks like a password setting")
            if p.suffix == ".sma":
                for m in MSG.finditer(text):
                    if NON_ASCII.search(m.group(2)):
                        problems.append(f"{rel}: non-ASCII player message {m.group(2)!r}")
    for line in problems:
        print("FAIL", line)
    print("OK" if not problems else f"{len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
