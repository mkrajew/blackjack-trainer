#!/usr/bin/env python3
"""Writes the DesignSystem color assets and `Palette.swift` from the color tables in docs/DESIGN.md.

DESIGN.md is the source of truth for colors. This script reads its tables ("App surfaces and text", "Status",
"Board", "Playing cards", "Actions" and "Mistake heatmap") and writes:
- one color set per token, with an Any and a Dark appearance, under App/DesignSystem/Colors.xcassets;
- App/DesignSystem/Foundations/Palette.swift, the Swift names for those assets (and the list the gallery shows);
- the app's AccentColor (the global tint of system controls), from the `accent` token.

It also recomputes every ratio in the "Contrast" table from the token values and fails if a pair is below what it
needs or differs from the ratio the table states.

Run from the repository root:
    python3 scripts/design-colors.py          # write the assets and Palette.swift
    python3 scripts/design-colors.py --check  # fail if they differ from DESIGN.md (CI runs this)
"""

import json
import pathlib
import re
import sys
import textwrap

DESIGN = pathlib.Path("docs/DESIGN.md")
CATALOG = pathlib.Path("App/DesignSystem/Colors.xcassets")
SWIFT = pathlib.Path("App/DesignSystem/Foundations/Palette.swift")
APP_ACCENT = pathlib.Path("App/BlackjackTrainer/Assets.xcassets/AccentColor.colorset/Contents.json")

# DESIGN.md section heading → asset folder and the heading of the Swift section.
GROUPS = {
    "App surfaces and text": ("Surfaces", "App surfaces and text"),
    "Status": ("Status", "Status"),
    "Board (drill table)": ("Board", "Board (drill table)"),
    "Playing cards": ("Cards", "Playing cards"),
    "Actions (strategy chart, legend, summary pills)": ("Actions", "Actions (strategy chart, legend, summary pills)"),
    "Mistake heatmap (Stats)": ("Heatmap", "Mistake heatmap (Stats)"),
}
ACTION_TOKENS = {"Hit": "hit", "Stand": "stand", "Double (D, Ds)": "double", "Split": "split", "Surrender": "surrender"}
ACTION_USE = "strategy chart cells, legend tags and summary pills"
CONTRAST_TOLERANCE = 0.1


class Token:
    def __init__(self, name, light, dark, use, group):
        self.name, self.light, self.dark, self.use, self.group = name, light, dark, use, group


def parse_value(text):
    """`#RRGGBB` or "black 4.5 %" / "white 4 %" → (r, g, b, alpha) with r, g, b as 0–255."""
    text = text.strip().strip("`")
    if m := re.fullmatch(r"#([0-9A-Fa-f]{6})", text):
        h = m.group(1)
        return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 1.0
    if m := re.fullmatch(r"(black|white) ([0-9.]+) %", text):
        level = 0 if m.group(1) == "black" else 255
        return level, level, level, float(m.group(2)) / 100
    raise ValueError(f"Unknown color value: {text!r}")


def table_rows(lines):
    """Rows of the first markdown table in `lines`, without the header and divider."""
    rows, started = [], False
    for line in lines:
        if line.startswith("|"):
            started = True
            rows.append([cell.strip() for cell in line.strip().strip("|").split("|")])
        elif started:
            break
    return rows[2:]


def sections(markdown):
    """`### heading` → its lines, for the sections under `## Color`."""
    result, current, in_color = {}, None, False
    for line in markdown.splitlines():
        if line.startswith("## "):
            in_color = line.strip() == "## Color"
            current = None
        elif in_color and line.startswith("### "):
            current = line[4:].strip()
            result[current] = []
        elif in_color and current:
            result[current].append(line)
    return result


def read_tokens(markdown):
    found = sections(markdown)
    tokens = []
    for heading, (folder, _) in GROUPS.items():
        if heading not in found:
            sys.exit(f"DESIGN.md has no section '### {heading}' under '## Color'")
        rows = table_rows(found[heading])
        if heading.startswith("Actions"):
            for action, _letter, fill_light, text_light, fill_dark, text_dark in rows:
                name = ACTION_TOKENS[action]
                label = action.split(" (")[0]
                tokens.append(Token(name, fill_light, fill_dark, f"{label} fill: {ACTION_USE}", folder))
                on = "on" + name[0].upper() + name[1:]
                tokens.append(Token(on, text_light, text_dark, f"{label} letter and label on `{name}`", folder))
        else:
            for name, light, dark, use in rows:
                tokens.append(Token(name.strip("`"), light, dark, use, folder))
    return tokens, found.get("Contrast", [])


def colorset(token):
    def entry(value, dark):
        r, g, b, a = parse_value(value)
        color = {
            "color": {
                "color-space": "srgb",
                "components": {"alpha": f"{a:.3f}", "blue": f"0x{b:02X}", "green": f"0x{g:02X}", "red": f"0x{r:02X}"},
            },
            "idiom": "universal",
        }
        if dark:
            color["appearances"] = [{"appearance": "luminosity", "value": "dark"}]
        return color

    return {"colors": [entry(token.light, False), entry(token.dark, True)], "info": {"author": "xcode", "version": 1}}


FOLDER = {"info": {"author": "xcode", "version": 1}}


def dump(value):
    return json.dumps(value, indent=2, sort_keys=True, separators=(",", " : ")) + "\n"


def expected_files(tokens):
    files = {CATALOG / "Contents.json": dump(FOLDER)}
    for folder in {t.group for t in tokens}:
        files[CATALOG / folder / "Contents.json"] = dump(FOLDER)
    for token in tokens:
        files[CATALOG / token.group / f"{token.name}.colorset" / "Contents.json"] = dump(colorset(token))
    files[SWIFT] = swift_source(tokens)
    files[APP_ACCENT] = dump(colorset(next(t for t in tokens if t.name == "accent")))
    return files


def doc_comment(text, indent):
    text = re.sub(r"\s+", " ", text.replace("“", '"').replace("”", '"')).strip()
    if not text.endswith("."):
        text += "."
    prefix = " " * indent + "/// "
    return "\n".join(textwrap.wrap(text, width=120, initial_indent=prefix, subsequent_indent=prefix))


def swift_string(text):
    text = re.sub(r"\s+", " ", text.replace("“", '"').replace("”", '"')).strip()
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def swift_source(tokens):
    lines = [
        "// Generated by scripts/design-colors.py from the color tables in docs/DESIGN.md. Do not edit by hand:",
        "// change DESIGN.md, then run `python3 scripts/design-colors.py`.",
        "",
        "import SwiftUI",
        "",
        "/// The color tokens of docs/DESIGN.md. Each one is an asset in `Colors.xcassets` with a light and a dark",
        "/// appearance. Use these instead of system or literal colors for anything the app draws itself.",
        "///",
        "/// A namespace rather than `ShapeStyle` members, because SwiftUI already has `.background`, `.fill` and",
        "/// `.separator` styles that would make `.foregroundStyle(.background)` ambiguous.",
        "public nonisolated enum Palette {",
    ]
    for heading, (folder, title) in GROUPS.items():
        lines.append(f"    // MARK: {title}")
        lines.append("")
        for token in (t for t in tokens if t.group == folder):
            lines.append(doc_comment(token.use, 4))
            lines.append(f'    public static let {token.name} = Color("{token.name}", bundle: #bundle)')
            lines.append("")
    lines += [
        "    // MARK: Gallery",
        "",
        "    /// A token as the component gallery lists it.",
        "    struct Token: Identifiable {",
        "        let name: String",
        "        let color: Color",
        "        let use: String",
        "        var id: String { name }",
        "    }",
        "",
        "    /// Every token by DESIGN.md section, in the order of the tables.",
        "    static let groups: [(title: String, tokens: [Token])] = [",
    ]
    for heading, (folder, title) in GROUPS.items():
        lines.append("        (")
        lines.append(f"            {swift_string(title)},")
        lines.append("            [")
        for token in (t for t in tokens if t.group == folder):
            lines.append(f"                Token(")
            lines.append(f"                    name: {swift_string(token.name)},")
            lines.append(f"                    color: {token.name},")
            lines.append(f"                    use: {swift_string(token.use)}")
            lines.append("                ),")
        lines.append("            ]")
        lines.append("        ),")
    lines.append("    ]")
    lines.append("}")
    return "\n".join(lines) + "\n"


def luminance(rgb):
    def channel(c):
        c = c / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (channel(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def check_contrast(tokens, contrast_lines):
    by_name = {t.name: t for t in tokens}
    problems = []
    rows = table_rows(contrast_lines)
    if not rows:
        return ["DESIGN.md has no Contrast table"]
    for foreground, background, _use, light, dark, needs in rows:
        fg, bg = by_name.get(foreground.strip("`")), by_name.get(background.strip("`"))
        if not fg or not bg:
            problems.append(f"Contrast row {foreground} on {background}: unknown token")
            continue
        for mode, stated in (("light", light), ("dark", dark)):
            fv, bv = parse_value(getattr(fg, mode)), parse_value(getattr(bg, mode))
            if fv[3] < 1 or bv[3] < 1:
                problems.append(f"Contrast row {foreground} on {background}: translucent token")
                continue
            ratio = contrast(fv[:3], bv[:3])
            if ratio + 1e-9 < float(needs):
                problems.append(f"{foreground} on {background} ({mode}): {ratio:.2f} is below {needs}")
            if abs(ratio - float(stated)) > CONTRAST_TOLERANCE:
                problems.append(f"{foreground} on {background} ({mode}): table says {stated}, computed {ratio:.2f}")
    return problems


def main():
    check = "--check" in sys.argv[1:]
    tokens, contrast_lines = read_tokens(DESIGN.read_text(encoding="utf-8"))
    files = expected_files(tokens)
    problems = check_contrast(tokens, contrast_lines)

    existing = {p for p in CATALOG.rglob("Contents.json")} if CATALOG.exists() else set()
    stale = sorted(existing - set(files))
    if check:
        for path, content in files.items():
            if not path.exists() or path.read_text(encoding="utf-8") != content:
                problems.append(f"{path} differs from DESIGN.md")
        problems += [f"{path} is not in DESIGN.md" for path in stale]
    else:
        for path in stale:
            path.unlink()
            if not any(path.parent.iterdir()):
                path.parent.rmdir()
        for path, content in files.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")

    for problem in problems:
        print(problem, file=sys.stderr)
    if problems:
        if check:
            print("Run `python3 scripts/design-colors.py` after changing DESIGN.md.", file=sys.stderr)
        sys.exit(1)
    print(f"{len(tokens)} color tokens {'match DESIGN.md' if check else 'written'}.")


if __name__ == "__main__":
    main()
