#!/usr/bin/env python3
"""Build PairPulse's static, crawlable pages (9-Dec-2026, AdSense readiness).

Writes, at the repo root:  about.html, methodology.html, contact.html, privacy.html, terms.html, disclaimer.html,
performance-methodology.html, learn/index.html, learn/<slug>.html, sitemap.xml, robots.txt.
Content lives in tools/site_pages.py. Re-run after editing it:   python3 tools/build_site.py
SITE_URL: change to the own domain once it is bought (also used for canonical links and the sitemap).
"""
import html, os, sys, datetime

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from site_pages import INFO, ARTICLES, CONTACT_EMAIL  # noqa: E402

SITE_URL = "https://aamirrehansh.github.io/fx-bias-dashboard/"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GC_CODE = "fxbias-aamir"
TODAY = datetime.date.today().isoformat()

LOGO = """<svg aria-hidden="true" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect width="100" height="100" rx="24" fill="#0d1b27"/><circle cx="36" cy="44" r="22" fill="#22d37f" fill-opacity=".9"/><circle cx="64" cy="56" r="22" fill="#6ea8ff" fill-opacity=".85"/><path d="M8 52 H30 L36 40 L44 66 L52 30 L58 58 L64 50 H92" fill="none" stroke="#fff" stroke-width="5.5" stroke-linejoin="round" stroke-linecap="round"/></svg>"""

NAV = [("./", "Dashboard"), ("about.html", "About"), ("methodology.html", "Methodology"), ("learn/", "Learn"), ("contact.html", "Contact")]
FOOT = [("about.html", "About"), ("methodology.html", "Methodology"), ("learn/", "Learn"), ("performance-methodology.html", "Performance & risk"),
        ("disclaimer.html", "Financial disclaimer"), ("privacy.html", "Privacy policy"), ("terms.html", "Terms of use"), ("contact.html", "Contact")]

# same rule as the dashboard: owner devices and ?nocount are not counted; only the public host
COUNTER = """<script>(function(){try{if(/[?&]nocount\\b/.test(location.search))localStorage.setItem("fx_nocount","1");
if(localStorage.getItem("fx_nocount")||localStorage.getItem("fx_owner_key")||/^(localhost|127\\.|$)/.test(location.hostname))return;
var s=document.createElement("script");s.async=true;s.src="https://gc.zgo.at/count.js";s.setAttribute("data-goatcounter","https://%s.goatcounter.com/count");document.head.appendChild(s);}catch(e){}})();</script>""" % GC_CODE


def footer_html(pre):
    links = "".join(f'<a href="{pre}{h}">{t}</a>' for h, t in FOOT)
    return f"""<footer class="sf"><div class="sf-in"><nav aria-label="Site">{links}</nav>
<p>PairPulse is an educational FX market dashboard. It is not investment advice. Trading foreign exchange on margin carries a high level of risk. Past performance does not guarantee future results.</p>
<p>© 2026 PairPulse · <a href="mailto:{CONTACT_EMAIL}">{CONTACT_EMAIL}</a></p></div></footer>"""


def page(rel, title, desc, body, active="", kind="info", crumb=None, extra_head=""):
    depth = rel.count("/")
    pre = "../" * depth
    url = SITE_URL + (rel[:-len("index.html")] if rel.endswith("index.html") else rel)
    nav = "".join(f'<a href="{pre}{h}"{" class=\"on\"" if h == active else ""}>{t}</a>' for h, t in NAV)
    crumb_html = ""
    if crumb:
        crumb_html = '<p class="crumb">' + " › ".join(f'<a href="{pre}{h}">{t}</a>' for h, t in crumb) + "</p>"
    full_title = f"{title} | PairPulse" if "PairPulse" not in title else title
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{html.escape(full_title)}</title>
<meta name="description" content="{html.escape(desc)}">
<link rel="canonical" href="{url}">
<meta property="og:type" content="{'article' if kind == 'article' else 'website'}">
<meta property="og:site_name" content="PairPulse">
<meta property="og:title" content="{html.escape(title)}">
<meta property="og:description" content="{html.escape(desc)}">
<meta property="og:url" content="{url}">
<meta property="og:image" content="{SITE_URL}icons/pp-512.png">
<meta name="theme-color" content="#121419">
<link rel="icon" href="{pre}icons/logo.svg" type="image/svg+xml">
<link rel="stylesheet" href="{pre}site.css?v=1">
{extra_head}{COUNTER}
</head>
<body>
<header class="sh"><div class="sh-in"><a class="sb" href="{pre}./">{LOGO}<span>Pair<b>Pulse</b></span></a>
<nav class="sn" aria-label="Main">{nav}</nav></div></header>
<main class="wrap">
{crumb_html}<h1>{html.escape(title)}</h1>
{body.strip()}
</main>
{footer_html(pre)}
</body>
</html>
"""


def write(rel, text):
    p = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8") as f:
        f.write(text)


def main():
    urls = [(SITE_URL, "1.0")]
    for pg in INFO:
        rel = pg["slug"] + ".html"
        active = rel if rel in [h for h, _ in NAV] else ""
        write(rel, page(rel, pg["title"], pg["description"], pg["body"], active=active, kind=pg.get("kind", "info")))
        urls.append((SITE_URL + rel, "0.6" if pg.get("kind") == "legal" else "0.8"))

    # Learn index
    tiles = "".join(f'<a class="tile" href="{a["slug"]}.html"><b>{html.escape(a["title"])}</b><span>{html.escape(a["description"])}</span></a>' for a in ARTICLES)
    body = f"""<p class="lede">Short, plain-language articles that explain the ideas behind every number on the PairPulse dashboard. Start with <a href="how-to-read-the-weekly-bias.html">how to read the weekly bias</a>.</p>
<div class="grid">{tiles}</div>
<div class="box warn"><p>These articles are educational. They are not investment advice. Trading foreign exchange on margin carries a high level of risk.</p></div>"""
    write("learn/index.html", page("learn/index.html", "Learn: FX bias, structure and risk explained", "Educational articles on currency strength, the COT report, news surprises, Dow structure, Fibonacci retracements, risk and performance.", body, active="learn/", crumb=[("./", "Home")]))
    urls.append((SITE_URL + "learn/", "0.9"))

    for i, a in enumerate(ARTICLES):
        rel = f"learn/{a['slug']}.html"
        prv = ARTICLES[i - 1] if i > 0 else None
        nxt = ARTICLES[i + 1] if i + 1 < len(ARTICLES) else None
        nav = '<div class="next">' + (f'<a href="{prv["slug"]}.html">← {html.escape(prv["title"])}</a>' if prv else "<span></span>") + \
              (f'<a href="{nxt["slug"]}.html">{html.escape(nxt["title"])} →</a>' if nxt else '<a href="./">All articles →</a>') + "</div>"
        body = f'<p class="meta">PairPulse Learn · by Aamir · {a.get("date", "9 December 2026")}</p>' + a["body"].strip() + \
            '<div class="box warn"><p>Educational content, not investment advice. Past performance does not guarantee future results.</p></div>' + nav
        ld = ('<script type="application/ld+json">{"@context":"https://schema.org","@type":"Article","headline":%s,"description":%s,'
              '"author":{"@type":"Person","name":"Aamir"},"publisher":{"@type":"Organization","name":"PairPulse"},"datePublished":"2026-12-09","mainEntityOfPage":"%s"}</script>\n') % (
            _json(a["title"]), _json(a["description"]), SITE_URL + rel)
        write(rel, page(rel, a["title"], a["description"], body, active="learn/", kind="article", crumb=[("./", "Home"), ("learn/", "Learn")], extra_head=ld))
        urls.append((SITE_URL + rel, "0.7"))

    sm = ['<?xml version="1.0" encoding="UTF-8"?>', '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">']
    sm += [f"  <url><loc>{u}</loc><lastmod>{TODAY}</lastmod><priority>{p}</priority></url>" for u, p in urls]
    sm.append("</urlset>")
    write("sitemap.xml", "\n".join(sm) + "\n")
    # note: crawlers read robots.txt only at a domain root, so this one takes effect once the site moves to its own domain
    write("robots.txt", f"User-agent: *\nAllow: /\n\nSitemap: {SITE_URL}sitemap.xml\n")
    print(f"wrote {len(INFO)} pages, {len(ARTICLES)} articles, sitemap with {len(urls)} urls")


def _json(s):
    import json
    return json.dumps(s, ensure_ascii=False)


if __name__ == "__main__":
    main()
