#!/usr/bin/env python3
"""Fail when a text button has no icon.

Build-free: it reads the Kotlin, Swift or Dart sources and needs no toolchain,
so it runs on every PR. The same file lives in prairie-android, prairie-apple
and prairie-smarttv; keep the copies identical.

The rule: a button that shows text also shows an icon that fits its action.

- The icon has to be there whenever the button is. `icon = null` is no icon.
- A wrapper component (a function, View or Widget named like a button) decides
  who supplies it. It draws one itself or requires one: callers are fine. The
  icon is optional or part of a content slot: each caller supplies one. There
  is no way to pass one: the wrapper itself is reported.
- Not text buttons, so not covered: icon-only buttons, selection controls
  (chips, tabs, segments: anything with a selected state), keypad and A-Z keys,
  cards or rows (more than one line of text, or a card layout), number and time
  readouts, and tap areas hidden from VoiceOver that repeat another button.

There is no baseline, allow list or disable comment on purpose: give the button
an icon. Only buttons that the platform draws from text alone are left out, by
structure: SwiftUI `.alert` and `.confirmationDialog` actions.
"""

import re
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

NAME = r"_?[A-Z]\w*(?:Button|Pill|Chip|Action)"
SELECTED = re.compile(r"\b(?:is)?[sS]elected\b|\bisActive\b|\bisCurrent\b|\bRole\.(?:Tab|RadioButton|Switch|Checkbox)\b")
KEYPAD = re.compile(r"^_?(?:Tv|TV)?(?:NumberPad|Keypad|Letter|Digit|PinKey)\w*$")


class Kotlin:
    ext = ".kt"
    skip = re.compile(r"/\w*[tT]est\w*/|/build/")
    raw = re.compile(
        r"\b(Button|TextButton|OutlinedButton|FilledTonalButton|ElevatedButton|AssistChip"
        r"|SuggestionChip|ExtendedFloatingActionButton)\s*(?=[({])"
    )
    icon = re.compile(r"\b\w*Icon\w*\s*\(|\bIcons\.|\bpainterResource\b|\bImageVector\b|\bImage\s*\(|\b\w*[iI]con\b|\b\w*[gG]lyph\b|\b\w+(?:ProviderMark|SignInLabel)\s*\(")
    no_icon = re.compile(r"\b\w*[iI]con\s*=\s*null\b|\bIconButton\b")
    text = re.compile(r"\b(?:Text|BasicText|AutoSizeText)\s*\(")
    definition = re.compile(r"\b(?:fun|class)\s+(?:<[^>]*>\s*)?(?:\w+\.)?(" + NAME + r")\s*\(")
    clickable = re.compile(r"(?<!@Composable )(?<!\.)\(\s*\)\s*->\s*Unit")
    slot = re.compile(r"\b(?:content|label|text|leading\w*|trailing\w*)\s*:\s*\(*\s*@Composable[^,]*->\s*Unit")
    required = re.compile(r"\b(?:\w*[iI]con|glyph)\s*:\s*(?:@Composable\s*)?[\w.]+\s*(?:,|$)")
    optional = re.compile(r"\b(?:\w*[iI]con|glyph)\s*:")


class Swift:
    ext = ".swift"
    skip = re.compile(r"/\w*Tests?/|Tests?\.swift$|/build/")
    raw = re.compile(r"(?<![\w.])(Button)\s*(?=[({])")
    icon = re.compile(r"\bsystemImage\b|\bsystemName\b|\b\w*Image\s*\(|\bLabel\s*[({]|\b\w*[iI]con\w*\b|\bsymbol\w*\b|\bglyph\b|\b\w*StarShape\s*\(")
    no_icon = re.compile(r"\b(?:systemImage|icon|symbol)\s*:\s*nil\b|\.labelStyle\(\.titleOnly\)")
    text = re.compile(r"\bText\s*\(")
    definition = re.compile(r"\bstruct\s+(" + NAME + r")\s*(?:<[^>]*>)?\s*:\s*View\b")
    clickable = re.compile(r"\(\s*\)\s*(?:async\s*)?->\s*Void|\bButton\b")
    slot = re.compile(r"@ViewBuilder|->\s*(?:Content|Label)\b")
    required = re.compile(r"\blet\s+(?:systemImage|systemName|\w*[iI]con|symbol\w*|glyph)\s*:\s*[\w.]+\s*$", re.M)
    optional = re.compile(r"\b(?:let|var)\s+(?:systemImage|systemName|\w*[iI]con|symbol\w*|glyph)\s*:")


class Dart:
    ext = ".dart"
    skip = re.compile(r"/test/|/integration_test/|/build/|\.g\.dart$")
    raw = re.compile(r"\b((?:Text|Elevated|Filled|Outlined)Button(?:\.tonal)?)\s*(?=\()")
    icon = re.compile(r"\bIcon\s*\(|\bIcons\.|\bImageIcon\b|\bicon\s*:|\b\w*[iI]con\b")
    no_icon = re.compile(r"\bicon\s*:\s*null\b|\bIconButton\b")
    text = re.compile(r"\bText\s*\(")
    definition = re.compile(r"\bclass\s+(" + NAME + r")\s+extends\s+\w*Widget\b")
    clickable = re.compile(r"\bVoidCallback\b|\bFunction\s*\(")
    slot = re.compile(r"\bfinal\s+Widget\s+(?:child|label)\b")
    required = re.compile(r"\brequired\s+this\.\w*[iI]con\b")
    optional = re.compile(r"\bthis\.\w*[iI]con\b")


NOT_CODE = re.compile(
    r"""//[^\n]*|/\*.*?(?:\*/|\Z)|\"{3}.*?(?:\"{3}|\Z)|'{3}.*?(?:'{3}|\Z)|"(?:\\.|[^"\\\n])*"?|'(?:\\.|[^'\\\n])*'?""", re.S
)


def mask(src):
    """Blank comments and string contents, keeping every offset."""

    def blank(m):
        code = m[0]
        edge = 0 if code[0] == "/" else 3 if code[:3] in ('"' * 3, "'" * 3) and len(code) >= 6 else 1
        inner = code[edge:len(code) - edge] if edge else code
        return code[:edge] + re.sub(r"[^\n]", " ", inner) + (code[len(code) - edge:] if edge else "")

    return NOT_CODE.sub(blank, src)


BRACKET = re.compile(r"[()\[\]{}]")


def close(src, i):
    """Index just past the bracket that closes the one at i."""
    depth = 0
    for m in BRACKET.finditer(src, i):
        depth += 1 if m[0] in "([{" else -1
        if not depth:
            return m.end()
    return len(src)


CLOSURE = re.compile(r"\s*(?:(\w+)\s*:\s*)?(?=\{)")


def call_at(src, i, lang):
    """Split the call whose `(` or `{` is at i into (arguments, [(label, closure)], end)."""
    args, closures = "", []
    if src[i] == "(":
        end = close(src, i)
        args, i = src[i:end], end
    if lang is Dart:
        return args, closures, i
    while m := CLOSURE.match(src, i):
        if closures and (lang is Kotlin or not m[1]):
            break
        if not closures and m[1]:
            break
        end = close(src, m.end())
        closures.append((m[1], src[m.end():end]))
        i = end
    return args, closures, i


def has_icon(lang, code):
    return bool(lang.icon.search(lang.no_icon.sub("", code)))


def classify(lang, src, m):
    """How a button component gets its icon: "ok", "caller", "missing" or None (not a text button)."""
    if lang is Kotlin:
        start = src.index("(", m.end() - 1)
        end = close(src, start)
        params = src[start + 1:end - 1]
        rest = re.compile(r"\s*(?::\s*[\w.<>?]+\s*)?(\{|=)?").match(src, end)
        if rest[1] == "{":
            body = src[rest.end() - 1:close(src, rest.end() - 1)]
        elif rest[1] == "=":
            stop = re.compile(r"\n(?=\S)").search(src, rest.end())
            body = src[rest.end():stop.start() if stop else len(src)]
        else:
            body = ""
        is_data = m[0].startswith("class")
        shows_text = is_data and re.search(r"\b(?:label|title|text)\s*:", params) or lang.text.search(body)
        required = any(lang.required.search(p.strip()) for p in split(params))
    else:
        start = src.index("{", m.end())
        body = params = src[start:close(src, start)]
        if lang is Dart:  # The State class holds the build method.
            state = re.search(r"\bclass\s+\w+\s+extends\s+State<" + m[1] + r">[^{]*(?=\{)", src)
            if state:
                body += src[state.end():close(src, state.end())]
        else:
            params = body.split("var body", 1)[0]
        shows_text = lang.text.search(body) or re.search(r"\bButton\s*\(\s*[^\W\d_]\w*\s*[,)]", body)
        required = lang.required.search(params)
    if not lang.clickable.search(params if lang is Kotlin else body) or KEYPAD.match(m[1]):
        return None
    if SELECTED.search(params) or lang is Dart and DART_SELECTED.search(body):
        return None
    if required:
        return "ok"
    if lang.optional.search(params) or lang.slot.search(params):
        return "caller"
    if has_icon(lang, body):
        return "ok"
    return "missing" if shows_text else None


def split(params):
    """Split a parameter list on its top-level commas."""
    parts, depth, last = [], 0, 0
    for i, c in enumerate(params):
        if c in "([{<":
            depth += 1
        elif c in ")]}" or c == ">" and params[i - 1] != "-":
            depth -= 1
        elif c == "," and not depth:
            parts.append(params[last:i])
            last = i + 1
    return parts + [params[last:]]


def exempt_regions(lang, src):
    """Spans whose buttons are not text buttons.

    SwiftUI alerts and confirmation dialogs draw no icons; Flutter's
    `Semantics(selected: ...)` marks a selection control.
    """
    spans = []
    if lang is Swift:
        for m in re.finditer(r"(?<!func )\b(?:alert|confirmationDialog)\s*(?=\()", src):
            spans.append((m.start(), call_at(src, m.end(), Swift)[2]))
    elif lang is Dart:
        for m in DART_SELECTED.finditer(src):
            spans.append((m.start(), close(src, m.start(1))))
    return spans


DART_SELECTED = re.compile(r"\bSemantics\s*(\()(?=\s*selected\s*:)")
SWIFT_VIEW = re.compile(r"\bstruct\s+([A-Z]\w*)[^{\n]*:\s*View\b[^{]*(?=\{)")
SWIFT_PART = re.compile(r"\b(?:func|var)\s+([a-z]\w*)[^{}]*?(?:->|:)\s*(?:some View|Text)\s*(?=\{)")
# A card layout, a live time or number readout, or a tap area that VoiceOver
# skips because another control does the same.
SWIFT_NOT_TEXT_BUTTON = re.compile(r"\b\w+CardLayout\b|\.monospacedDigit\(\)|\.accessibilityHidden\(true\)")
SWIFT_MODIFIERS = re.compile(r"(?:\s*\.\w+(?:\([^()]*(?:\([^()]*\)[^()]*)*\))?)*")
SWIFT_USE = re.compile(r"(?<![\w.])([A-Za-z]\w*)\b(?!\s*:)")


def swift_parts(masked):
    """The views a Swift label can be built from: ({View: body}, {path: {helper: body}})."""
    views, parts = {}, defaultdict(dict)
    for path, src in masked.items():
        for m in SWIFT_VIEW.finditer(src):
            views[m[1]] = src[m.end():close(src, m.end())]
        for m in SWIFT_PART.finditer(src):
            parts[path][m[1]] = src[m.end():close(src, m.end())]
    return views, parts


def expand(code, views, parts):
    """A Swift label plus the bodies of the views and helpers it names."""
    names = dict.fromkeys(SWIFT_USE.findall(code))
    return code + "".join(views.get(n) or parts.get(n) or "" for n in names if n != "body")


def check_call(lang, args, closures, wrapper, views=None, parts=None):
    """True when this call shows text and no icon."""
    shown = args
    titled = wrapper
    if lang is Swift and not wrapper:
        labelled = [c for name, c in closures if name == "label"]
        titled = bool(re.match(r"\(\s*(?!action\b|role\b|intent\b)[^\s)]", args))
        # `Button(action: x) { label }` against `Button(title) { action }`.
        if not labelled and re.search(r"\baction\s*:", args) and not titled:
            labelled = [c for _, c in closures]
        shown = args + expand("".join(labelled), views or {}, parts or {})
    else:
        shown += "".join(c for _, c in closures)
    if has_icon(lang, shown):
        return False
    texts = len(lang.text.findall(shown))
    return titled or texts == 1


def scan(lang, sources):
    """Yield (path, line, name, message) for each text button with no icon."""
    masked = {path: mask(src) for path, src in sources.items()}
    views, parts = swift_parts(masked) if lang is Swift else ({}, {})
    defs = defaultdict(list)
    found = []
    for path, src in masked.items():
        for m in lang.definition.finditer(src):
            kind = classify(lang, src, m)
            if kind == "missing" and lang is Swift:
                body = src[m.end():close(src, src.index("{", m.end()))]
                kind = "ok" if has_icon(lang, expand(body, {}, parts[path])) else kind
            defs[m[1]].append((path, kind, m.start()))
            if kind == "missing":
                found.append((path, m.start(), m[1], "draws text and has no way to show an icon; add a required icon"))
    wrapper = re.compile(r"(?<![\w.])(" + "|".join(sorted(defs, key=len, reverse=True)) + r")\s*(?=[({])") if defs else None
    for path, src in masked.items():
        spans = exempt_regions(lang, src)
        declared = {m.start(1) for m in lang.definition.finditer(src)}
        seen = set()
        for pattern in (wrapper, lang.raw):
            for m in pattern.finditer(src) if pattern else ():
                at = m.start(1)
                if at in declared or at in seen or any(a <= at < b for a, b in spans):
                    continue
                seen.add(at)
                own = pattern is wrapper
                if own:
                    options = defs[m[1]]
                    near = [d for d in options if d[0] == path] or [
                        d for d in options if d[0].split("/")[0] == path.split("/")[0]
                    ] or options
                    if not any(kind == "caller" for _, kind, _ in near):
                        continue
                args, closures, end = call_at(src, m.end(), lang)
                modifiers = src[end:end + 400].split("\n\n")[0] if lang is Swift else ""
                if SELECTED.search(args + modifiers):
                    continue
                if lang is Swift and SWIFT_NOT_TEXT_BUTTON.search(expand("".join(c for _, c in closures), {}, parts[path]) + SWIFT_MODIFIERS.match(modifiers)[0]):
                    continue
                if check_call(lang, args, closures, own, views, parts.get(path)):
                    found.append((path, at, m[1], "shows text with no icon; add one that fits the action"))
    for path, at, name, message in sorted(found):
        yield path, sources[path].count("\n", 0, at) + 1, name, message


def main():
    root = Path(__file__).resolve().parents[1]
    listed = subprocess.run(
        ["git", "ls-files", "-co", "--exclude-standard"], cwd=root, check=True, capture_output=True, encoding="utf-8"
    ).stdout.splitlines()
    total = failures = 0
    for lang in (Kotlin, Swift, Dart):
        paths = [p for p in listed if p.endswith(lang.ext) and not lang.skip.search("/" + p) and (root / p).is_file()]
        sources = {p: (root / p).read_text(encoding="utf-8") for p in paths}
        total += len(paths)
        for path, line, name, message in scan(lang, sources):
            failures += 1
            print(f"::error file={path},line={line}::{path}:{line}: {name} {message}.")
    if not total:
        sys.exit("No Kotlin, Swift or Dart sources found.")
    if failures:
        sys.exit(f"{failures} text buttons have no icon. See the rule at the top of scripts/check-button-icons.py.")
    print(f"Every text button in {total} files has an icon.")


if __name__ == "__main__":
    main()
