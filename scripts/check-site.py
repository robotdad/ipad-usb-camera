#!/usr/bin/env python3
"""Check site links/assets and repository Markdown links without dependencies."""
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit
import re
import sys
import xml.etree.ElementTree as ET
ROOT = Path(__file__).resolve().parent.parent
SITE = ROOT / "docs"
errors = []
class Page(HTMLParser):
    def __init__(self, path):
        super().__init__(convert_charrefs=True)
        self.path, self.ids, self.links = path, set(), []
        self.title = self.lang = False
    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == "html": self.lang = attrs.get("lang") == "en"
        if tag == "title": self.title = True
        if attrs.get("id"):
            if attrs["id"] in self.ids: errors.append(f"{self.path}: duplicate id {attrs['id']}")
            self.ids.add(attrs["id"])
        if tag == "img" and "alt" not in attrs: errors.append(f"{self.path}: image missing alt")
        for name in ["href", "src"]:
            if name in attrs: self.links.append(attrs[name])
pages = {}
for path in SITE.glob("*.html"):
    page = Page(path); page.feed(path.read_text()); pages[path.resolve()] = page
    if not page.lang or not page.title: errors.append(f"{path}: missing language/title")
def check_link(path, link, html=False):
    url = urlsplit(link)
    if url.scheme or url.netloc: return
    if url.path.startswith("/"):
        errors.append(f"{path}: root-relative path breaks project Pages: {link}"); return
    target = (path.parent / unquote(url.path)).resolve() if url.path else path.resolve()
    if target.is_dir(): target = target / "index.html"
    if not target.exists(): errors.append(f"{path}: broken local link {link}")
    elif html and url.fragment and target in pages and url.fragment not in pages[target].ids:
        errors.append(f"{path}: missing anchor {link}")
for path, page in pages.items():
    for link in page.links: check_link(path, link, True)
for path in list(ROOT.glob("*.md")) + list((SITE/"guide").glob("*.md")) + [ROOT/"NativeCamera/README.md"]:
    text = re.sub(r"\x60{3}.*?\x60{3}", "", path.read_text(), flags=re.S)
    for link in re.findall(r"\[[^\]]*\]\(([^)\s]+)\)", text): check_link(path, link)
for path in SITE.rglob("*.svg"):
    try:
        tree = ET.parse(path)
        if tree.getroot().tag != "{http://www.w3.org/2000/svg}svg": errors.append(f"{path}: not SVG")
        for element in tree.iter():
            if element.tag.endswith("script"): errors.append(f"{path}: script in SVG")
            if path.name not in {"concept-board.svg", "loopback-colors.svg", "loopback-final-review.svg"} and element.tag.endswith("image"):
                errors.append(f"{path}: icon/illustration master contains embedded imagery")
    except ET.ParseError as e: errors.append(f"{path}: {e}")
if errors: print("\n".join(errors)); sys.exit(1)
print(f"PASS: {len(pages)} HTML pages, local assets/anchors, Markdown links, and SVG vector masters.")
