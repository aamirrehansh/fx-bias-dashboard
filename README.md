# FX Weekly Bias dashboard

Installable offline web app (PWA) for the weekly Sarmaaya-based currency bias model.
Open https://aamirrehansh.github.io/fx-bias-dashboard/ and install it to the home screen.

- `data/weeks.js` – every weekly model since 19–23 Oct 2026 (built by `tools/extract_weeks.py` from the Excel files).
- `data/rates.js` – bundled ECB daily rates (performance works offline); refreshed from frankfurter.dev when online.
- `data/plan.csv` – current week's plan, read by the MT5 **FX Bias Monitor** EA (`mt5/`).
- Live values: the EA writes `data/live.json` to the `live` branch; the app reads it via the GitHub API.

## Public vs private data (6 Dec 2026)

The link is shared, so this public repo holds no account data.

- The MT5 EAs upload their full live files (balances, $ P/L, lots, all accounts) to the **private** repo `aamirrehansh/fx-bias-private`, branch `live` (EA input `GitHubRepo`).
- `.github/workflows/public-live.yml` runs every 5 minutes (Sun–Fri UTC), reads the private files with the secret `PRIVATE_DATA_TOKEN` (read-only on the private repo) and writes the public part here (`tools/publish_public.py`): the model feed and the 5ers trades with entry, SL and TP. No balances, $ P/L, lots, risk, OneRoyal or FTMO trades.
- Owner view: About → Access → Owner unlock with a read-only GitHub key for the private repo. The key stays in that browser only.

## Public pages and Learn articles (9 Dec 2026)
About, Methodology, Contact, legal pages and the `learn/` articles are static HTML built from `tools/site_pages.py`:
`python3 tools/build_site.py` (also writes `sitemap.xml` and `robots.txt`). Change `SITE_URL` in `tools/build_site.py` when the site moves to its own domain.
