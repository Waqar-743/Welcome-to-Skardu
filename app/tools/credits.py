"""python app/tools/credits.py : makes app/public/credits.html from app/credits/*.md"""
from html import escape
from pathlib import Path
import re
app = Path(__file__).resolve().parents[1]
def line(s): return re.sub(r"\[([^]]+)\]\(([^)]+)\)", r'<a href="\2">\1</a>', re.sub(r"`([^`]+)`", r"<code>\1</code>", escape(s, quote=False)))
page = ['<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Credits | Sarfaranga Rally</title><style>body{max-width:70ch;margin:2rem auto;padding:0 1rem;font:17px/1.55 system-ui;background:#151b1b;color:#eee8da;overflow-wrap:anywhere}a{color:#ffbd37}li{margin:.5em 0}</style><p><a href="./">Back to Sarfaranga Rally</a></p>']
for name in ("world", "cars", "stage", "ui"):
    rows, items = (app / "credits" / f"{name}.md").read_text("utf-8-sig").splitlines(), []
    for r in rows + [""]:
        if r.startswith("- "): items.append(f"<li>{line(r[2:])}</li>"); continue
        if items: page.append("<ul>" + "".join(items) + "</ul>"); items = []
        if r.startswith("#"): n = len(r) - len(r.lstrip("#")); page.append(f"<h{n}>{line(r.strip('# '))}</h{n}>")
        elif r.strip(): page.append(f"<p>{line(r)}</p>")
(app / "public" / "credits.html").write_text("\n".join(page), "utf-8", newline="\n")
