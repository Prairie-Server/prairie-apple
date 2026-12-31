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

CODE = (
    r"\w+(?:[?!]*\.\w+|\(\))*[?!]*\.(?:status|state|phase|role|\w+Status)\b"
    r"(?:[?!]*\.(?:rawValue|name|orEmpty\(\)))*[?!]*"
)
SHOWN = r"\b(?:Text|BasicText|AutoSizeText|SelectableText)\s*\(\s*(?:text\s*[=:]\s*|verbatim\s*:\s*)?"
SWIFT_SHOWN = r"\b(?:Text|Label)\s*\(\s*(?:verbatim\s*:\s*)?"
FALLBACK = re.compile(CODE + r"\s*(?:(?:\?\?|\?:).*)?", re.S)

# Per language: a code as the whole text, where a text starts, a capitalized code.
RULES = {
    ".kt": [
        re.compile(SHOWN + CODE + r"\s*(?:[,)+]|\?:)"),
        re.compile(SHOWN),
        re.compile(CODE + r"\.(?:lowercase\(\)\.)?(?:replaceFirstChar|capitalize)\b"),
    ],
    ".swift": [
        re.compile(SWIFT_SHOWN + CODE + r"\s*(?:[,)+]|\?\?)"),
        re.compile(SWIFT_SHOWN),
        re.compile(CODE + r"\.(?:localizedCapitalized|capitalized)\b"),
    ],
    ".dart": [
        re.compile(SHOWN + CODE + r"\s*(?:[,)+]|\?\?)"),
        re.compile(SHOWN),
        re.compile(CODE + r"\[0\]\.toUpperCase\b"),
    ],
}
TESTS = re.compile(r"/\w*[tT]ests?\w*/|/integration_test/|/build/|Tests?\.\w+$|_test\.dart$|\.g\.dart$")
OPENING = {
    ".kt": re.compile(r'(?P<raw>)(?P<quote>"""|")'),
    ".swift": re.compile(r'(?P<raw>#*)(?P<quote>"""|")'),
    ".dart": re.compile(r"""(?P<raw>\br)?(?P<quote>\"{3}|'{3}|"|')"""),
}
KOTLIN_CHAR = re.compile(r"'(?:\\.[^'\n]*|[^'\\\n])'")


def tokenize(extension, source):
    """Blank comments and literal text, keeping every offset and all interpolated code.

    Returns the code and `{start of a string: [(start, end) of each interpolation]}`.
    """
    out, strings = list(source), {}

    def blank(start, end):
        for i in range(start, end):
            if out[i] != "\n":
                out[i] = " "

    def comment(i):
        if source.startswith("//", i):
            end = source.find("\n", i)
            return len(source) if end < 0 else end
        depth = 0
        while i < len(source):
            if source.startswith("/*", i):
                depth, i = depth + 1, i + 2
            elif source.startswith("*/", i):
                depth, i = depth - 1, i + 2
                if not depth:
                    break
            else:
                i += 1
        return i

    def string(start, opening):
        raw, quote = opening["raw"] or "", opening["quote"]
        # Swift's `#"` needs the same number of # signs to end or interpolate.
        ending = quote + (raw if extension == ".swift" else "")
        interpolation = "\\" + raw + "(" if extension == ".swift" else "${"
        interpolates = extension != ".dart" or not raw
        escape = "\\" + raw if extension == ".swift" else "" if raw or extension == ".kt" and len(quote) == 3 else "\\"
        found, i = [], opening.end()
        while i < len(source):
            if source.startswith(ending, i):
                i += len(ending)
                break
            if interpolates and source.startswith(interpolation, i):
                inner = i + len(interpolation)
                end = code(inner, interpolation[-1])
                found.append((inner, end - 1))
                blank(i, inner)
                blank(end - 1, end)
                i = end
            elif escape and source.startswith(escape, i):
                blank(i, min(i + len(escape) + 1, len(source)))
                i += len(escape) + 1
            elif source[i] == "\n" and len(quote) == 1:
                break
            else:
                blank(i, i + 1)
                i += 1
        strings[start] = found
        return i

    def code(i, opened=""):
        """Read code from i to the end, or past the bracket that closes `opened`."""
        closing, depth = {"(": ")", "{": "}"}.get(opened), 1
        while i < len(source):
            if source.startswith(("//", "/*"), i):
                end = comment(i)
                blank(i, end)
                i = end
            elif opening := OPENING[extension].match(source, i):
                i = string(i, opening)
            elif extension == ".kt" and (char := KOTLIN_CHAR.match(source, i)):
                blank(i, char.end())
                i = char.end()
            else:
                if source[i] == opened:
                    depth += 1
                elif source[i] == closing:
                    depth -= 1
                i += 1
                if opened and not depth:
                    break
        return i

    code(0)
    return "".join(out), strings


def scan(extension, sources):
    """`[(path, line, text)]` for the raw codes shown in `{path: source}`."""
    whole, shown, capitalized = RULES[extension]
    found = set()
    for path, source in sources.items():
        code, strings = tokenize(extension, source)
        ends = [m.end() for rule in (whole, capitalized) for m in rule.finditer(code)]
        for match in shown.finditer(code):
            for start, end in strings.get(match.end(), ()):
                if FALLBACK.fullmatch(code[start:end].strip()):
                    ends.append(end)
        for end in ends:
            line = code.count("\n", 0, end) + 1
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
