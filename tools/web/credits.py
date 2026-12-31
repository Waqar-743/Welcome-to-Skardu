"""python3 tools/web/credits.py DIR"""
from html import escape
from pathlib import Path
import re
import sys

docs = Path(__file__).resolve().parents[2] / "docs"
page = ['''<!doctype html>
<html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Credits | Sarfaranga Rally</title>
<style>
body{max-width:70ch;margin:2rem auto;padding:0 1rem;font:17px/1.55 system-ui;color:#172731;overflow-wrap:anywhere}
h2{margin-top:2em;line-height:1.25}li{margin:.6em 0}a{color:#065d89}
</style>
<a href="./">Sarfaranga Rally</a>''']

for path in [docs / "CREDITS.md", *sorted((docs / "credits").glob("*.md"))]:
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines[0].startswith("# "):
        page.append(f"<h2>{escape(path.stem.title())}</h2>")
    listing = False
    for line in lines + [""]:
        item = line.startswith(("- ", "* "))
        if listing != item:
            page.append("<ul>" if item else "</ul>")
            listing = item
        if not line.strip():
            continue
        tag = "li" if item else "p"
        if line.startswith(("# ", "## ")):
            tag = "h1" if line == "# Credits" else "h2"
            line = line.lstrip("# ")
        text = escape(line[2:] if item else line)
        text = re.sub(r"\[([^\]]+)\]\((https?://[^)]+)\)", r'<a href="\2">\1</a>', text)
        text = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", text)
        page.append(f"<{tag}>{text}</{tag}>")

page.append("</html>")
(Path(sys.argv[1]) / "credits.html").write_text("\n".join(page), encoding="utf-8")
