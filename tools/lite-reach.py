#!/usr/bin/env python3
"""What Ferrata (Lite) compiles that nothing in Lite calls (#295; Codex on PR #318).

Lite leaves out everything Premium's (owner, 2026-12-18: "remove from Lite anything that is Premium"):
whole files under premium/source, and in the shared files the members annotated (:premium), with
(:lite) twins where shared code calls in. A helper only a Premium page or feature calls, left shared
by mistake, still compiles into Lite, and no compiler error says so: it is simply never called there.
This finds such helpers. It reads the shared code as Lite's build has it (source/*.mc, not the tests,
without the members of the annotations lite.jungle and the jungles before it leave out), and walks the
calls from the app's entry points to a fixed point: App's callbacks, and a class's callbacks (the
system's onUpdate, onKey, initialize ...) once something live constructs that class (new Class, or new
of a class extending it). Whatever is left is compiled into Lite and never called there.

By name, so approximate: a function counts as called when a live function names it, a module's by
Module.name (or by its bare name in its file, a class nested in the module included), a class's by
.name or its bare name anywhere. It over-counts calls (a name shared by two functions keeps both),
never under-counts, so what it reports is uncalled indeed; a bare-name match can hide a Premium method
of the same name as a live one. KNOWN lists what is uncalled in Lite on purpose: the probes the unit
tests use, in every build. tools/tests/test_lite_reach.py holds the report to KNOWN exactly, both ways,
so a new uncalled helper fails, and so does a KNOWN entry that is called again or gone.

What it cannot find: code Lite calls whose result only Premium reads (a producer: a count kept, a value
stored for a Premium page), which is called, so live. Those were taken out of Lite by hand (#295: the
battery's Drain, the time per grade, the boundaries passed, page 37's sums, the destination, the time
per screen) and EditionTest.premiumNames names them.

    python3 tools/lite-reach.py          the uncalled functions, Module.name each, one a line
"""
import pathlib
import re
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
# The annotations Lite's build leaves out: monkey.jungle's replay, ferrata.jungle's demo,
# phone.jungle's nophone, lite.jungle's premium and dev; and the unit tests'.
EXCLUDED = {"replay", "demo", "nophone", "premium", "dev", "test"}
# What the system calls: Toybox's callbacks, and initialize.
ROOTS = {"initialize", "onStart", "onStop", "getInitialView", "onUpdate", "onLayout", "onShow", "onHide",
         "onKey", "onKeyPressed", "onKeyReleased", "onMenu", "onSelect", "onBack", "onNextPage",
         "onPreviousPage", "onTap", "onSwipe", "onSettingsChanged", "onComplete", "onError", "onPhone",
         "onHold", "onRelease"}
# Uncalled in Lite on purpose, Module.name (or Class.name).
KNOWN = {
    # Probes of shared code the unit tests call, in every build.
    "Climb.clockText", "State.nextHard", "Route.hardest", "Route.knownPoints", "Draw.text", "Feed.on",
    "FlowDraw.draw", "PageSet.keep", "PageSet.reset", "PageSet.premium", "Widgets.inkPastEdge",
    "Widgets.columnFilledCorner",
    # Ferrata Demo's stops (#208), which ActivityTest checks in every build.
    "Numbers.demoRested",
    # The replay's input (#57), made only by the replay build's Feed.sensors, which the tests drive in
    # every build.
    "ReplayInput.initialize",
}


def strip(line):
    line = re.sub(r'"([^"\\]|\\.)*"', '""', line)
    line = re.sub(r"'([^'\\]|\\.)*'", "''", line)
    return re.sub(r"//.*", "", line)


# Each class's parent, its name alone, as functions() reads them.
PARENTS = {}
# The app's entry, the manifest's entry="App": constructed by the system.
ENTRY = "App"


def functions(root=REPO):
    """Each function Lite compiles from source/: (Container.name, container, kind, name, body)."""
    out = []
    for path in sorted((root / "source").glob("*.mc")):
        lines = [strip(l) for l in path.read_text().split("\n")]
        stack = []          # (kind, name, depth at which it opened)
        depth = 0
        pending = []
        i = 0
        while i < len(lines):
            line = lines[i]
            ann = re.match(r"^\s*\((:[^)]*)\)\s*(.*)$", line)
            if ann:
                pending = re.findall(r":(\w+)", ann.group(1))
                line = ann.group(2)
                if not line.strip():
                    i += 1
                    continue
            fn = re.match(r"^\s*(?:(?:static|hidden|private|public)\s+)*function\s+(\w+)\s*\(", line)
            if fn:
                body, d, opened, j = [], 0, False, i
                while j < len(lines):
                    s = line if j == i else lines[j]
                    body.append(s)
                    d += s.count("{") - s.count("}")
                    opened = opened or "{" in s
                    if opened and d <= 0:
                        break
                    j += 1
                if not set(pending) & EXCLUDED:
                    kind, cname = stack[-1][:2] if stack else ("module", "$")
                    out.append((f"{cname}.{fn.group(1)}", cname, kind, fn.group(1), "\n".join(body), path.name))
                pending = []
                i = j + 1
                continue
            block = re.match(r"^\s*(module|class)\s+(\w+)(?:\s+extends\s+([\w.]+))?", line)
            if block and not set(pending) & EXCLUDED:
                stack.append((block.group(1), block.group(2), depth))
                if block.group(1) == "class":
                    PARENTS[block.group(2)] = (block.group(3) or "").split(".")[-1]
            # Any other declaration, with modifiers or not (static const ...), takes its annotation.
            if re.match(r"^\s*(?:(?:static|hidden|private|public|protected)\s+)*(var|const|class|module|enum)\b", line):
                pending = []
            depth += line.count("{") - line.count("}")
            while stack and depth <= stack[-1][2]:
                stack.pop()
            i += 1
    return out


def constructed(name, text, seen=None):
    """Whether live code constructs the class name, or one extending it."""
    seen = seen if seen is not None else set()
    if name == ENTRY:
        return True
    if name in seen:
        return False
    seen.add(name)
    kids = [c for c, p in PARENTS.items() if p == name and c != name]
    return (re.search(r"\bnew\s+(?:\w+\.)*" + name + r"\s*\(", text) is not None
            or any(constructed(c, text, seen) for c in kids))


def uncalled(root=REPO):
    PARENTS.clear()
    fs = functions(root)
    live = set()
    grown = True
    while grown:
        grown = False
        text = "\n".join(fs[k][4] for k in live)
        for k, (_, cname, kind, name, _, file) in enumerate(fs):
            if k in live:
                continue
            if name in ROOTS:
                # A callback: the system calls it once its class is made, or the module's (none here).
                hit = kind == "module" or constructed(cname, text)
            elif kind == "module":
                # By its bare name inside the module, a class nested in it included: its file.
                inside = "\n".join(fs[m][4] for m in live if fs[m][5] == file)
                hit = (re.search(r"\b" + cname + r"\." + name + r"\b", text)
                       or re.search(r"(?<![\w.])" + name + r"\s*\(|method\(:" + name + r"\)", inside))
            else:
                hit = re.search(r"(?<![\w.])" + name + r"\s*\(|\." + name + r"\s*\(|:" + name + r"\b", text)
            if hit:
                live.add(k)
                grown = True
    return sorted({fs[k][0] for k in range(len(fs)) if k not in live})


def main():
    found = uncalled()
    for name in found:
        print(name)
    new = sorted(set(found) - KNOWN)
    if new:
        print(f"\n{len(new)} uncalled in Lite and not KNOWN: {', '.join(new)}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
