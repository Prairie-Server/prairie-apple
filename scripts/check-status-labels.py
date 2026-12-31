#!/usr/bin/env python3
"""Fail when a screen shows a server status code instead of words for it.

A status, state, phase or role arrives as a code: `completed`, `in_progress`.
People should read "Completed" or "In progress". Map each known code to its
label, and give an unknown one spaces and a capital letter.

Build-free: it reads the Kotlin, Swift or Dart sources and needs no toolchain,
so it runs on every PR. The same file lives in prairie-android, prairie-apple
and prairie-smarttv; keep the copies identical.

Reported:

- a code shown as it is: `Text(run.status)`, or inside the text's string;
- a code dressed up by capitalizing it: `run.status.capitalized`. That leaves
  underscores in and can't be translated.

There is no baseline, allow list or disable comment on purpose: write a label.
"""

import re
import subprocess
import sys
from pathlib import Path

CODE = r"\w+(?:[?!]?\.\w+|\(\))*[?!]?\.(?:status|state|phase|role|\w+Status)\b"
SHOWN = r"\b(?:Text|BasicText|AutoSizeText|SelectableText)\s*\(\s*(?:text\s*[=:]\s*|verbatim\s*:\s*)?"
STRING = r'"(?:[^"\\\n]|\\[^(]|\\\((?:[^()"\n]|\([^()\n]*\))*\))*?'
QUOTED = r"'(?:[^'\\\n]|\\.)*?"

# Per language: a code as the whole text, inside its string, or capitalized.
RULES = {
    ".kt": [
        re.compile(SHOWN + CODE + r"(?:\.orEmpty\(\))?\s*(?:[,)+]|\?:)"),
        re.compile(SHOWN + STRING + r"\$\{" + CODE + r"\}"),
        re.compile(CODE + r"[?!]*\.(?:lowercase\(\)\.)?(?:replaceFirstChar|capitalize)\b"),
    ],
    ".swift": [
        re.compile(SHOWN + CODE + r"\s*(?:[)+]|\?\?)"),
        re.compile(SHOWN + STRING + r"\\\(" + CODE + r"\)"),
        re.compile(CODE + r"[?!]?\.(?:localizedCapitalized|capitalized)\b"),
    ],
    ".dart": [
        re.compile(SHOWN + CODE + r"!?\s*(?:[,)+]|\?\?)"),
        re.compile(SHOWN + "(?:" + STRING + "|" + QUOTED + ")" + r"\$\{" + CODE + r"\}"),
        re.compile(CODE + r"!?\[0\]\.toUpperCase\b"),
    ],
}
TESTS = re.compile(r"/\w*[tT]ests?\w*/|/integration_test/|/build/|Tests?\.\w+$|_test\.dart$|\.g\.dart$")
COMMENT = re.compile(r"/\*.*?\*/|(?<![:\"'\w])//[^\n]*", re.S)


def scan(extension, sources):
    """`[(path, line, text)]` for the raw codes shown in `{path: source}`."""
    found = set()
    for path, source in sources.items():
        code = COMMENT.sub(lambda m: re.sub(r"[^\n]", " ", m[0]), source)
        for rule in RULES[extension]:
            for match in rule.finditer(code):
                line = code.count("\n", 0, match.end()) + 1
                found.add((path, line, source.splitlines()[line - 1].strip()))
    return sorted(found)


def main():
    root = Path(__file__).resolve().parent.parent
    listed = subprocess.run(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "--", *(f"*{e}" for e in RULES)],
        cwd=root, capture_output=True, text=True, encoding="utf-8", check=True,
    ).stdout.splitlines()
    files = [f for f in listed if (root / f).is_file() and not TESTS.search("/" + f)]
    if not files:
        sys.exit("No source files found; the check would pass on nothing.")
    found = []
    for extension in RULES:
        found += scan(extension, {
            f: (root / f).read_text(encoding="utf-8-sig") for f in files if f.endswith(extension)
        })
    for path, line, text in found:
        print(f"::error file={path},line={line}::Shows a raw status code; map it to a label: {text}")
    if found:
        sys.exit(1)
    print(f"No raw status codes shown ({len(files)} files).")


if __name__ == "__main__":
    main()
