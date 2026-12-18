# AGENTS.md — working on Better Calatagan

The single source of truth for any AI agent (Claude Code, Codex, Cursor, Copilot, …) or new
contributor. Read it before changing anything. When you change how the project works, **update
this file in the same commit**. It is the project's memory.

- **What this is:** an independent, static civic-information site for the Municipality of
  Calatagan, Batangas, Philippines. Every figure is traced to a government source.
- **Repo:** `marcxxv/bettercalatagan` · **Host:** Vercel · **Default branch:** `main`
  (pushing to `main` deploys).
- **Deeper reading:** `README.md` (overview) · `CONTRIBUTING.md` (evidence rules) ·
  `SOURCES.md` (source inventory) · `docs/agent-reference.md` (design, data, search, reader and SEO notes) · `docs/adr/` (decisions) · `docs/data-pipelines.md` (data
  runbook) · `CHANGELOG.md` (data and code history).

---

## 1. Non-negotiables

Breaking any of these is a defect, whatever else improves.

1. **Every civic fact has a source.** A figure without a `SourceReference` does not ship. Never
   invent, estimate or "fill in" a number, name, date or contact detail. If a source is
   unreachable, say so; do not guess.
2. **Withheld means withheld.** `WITHHELD` in `src/data/municipality.ts` lists facts deliberately
   not published (land area, current officials, office contacts, …). CI greps the built site for
   the specific withheld values (`.github/workflows/ci.yml`). Never render them, not even in alt
   text, JSON-LD, search index, `llms.txt` or comments that ship.
3. **No unverified officials.** Election results ≠ incumbency. CI fails if certain surnames appear
   in HTML. No biographies, evaluations or characterisations of anyone.
4. **Independence is explicit.** Never imitate an official government site: no seals, crests or
   "official" claims. The banner "An independent civic project — not an official government
   website" stays. Maintainer-authorised exception (ADR 0012): the overview history section may
   show the supplied seal as a captioned stylised rendition, never as site branding or proof of
   government affiliation. How the seal medallion works is in
   `docs/agent-reference.md` §5; keep its face asset unchanged.
5. **Provenance fields mean what they say.** `asOf` = period the data describes; `lastVerified` =
   when a *person* checked the source; `accessedOn` = when a URL was actually opened. Scripts
   never set `lastVerified`. Review dates in data modules are explicit literals, never derived
   from generated timestamps. Never set `accessedOn` for a URL you did not open.
6. **Publish disagreements; don't pick winners silently.** See CONTRIBUTING.md.
7. **Never disable TLS verification.** DILG's missing intermediate certificate is supplied from
   `certs/`.
8. **Archived ≠ current.** Documents from the former municipal site are historical records; label
   them so.

## 2. Stack and commands

Astro 7 (static output, no adapter), TypeScript, Zod 4 (`z.record` takes key and value schemas), Vitest, ESLint. Node ≥ 22.12. No
framework runtime, no Tailwind, no analytics, and the site itself has no backend or database
(ADR 0002). The one exception to "no third-party requests" is the barangay map (ADR 0011). Runtime deps: `astro`, `zod`, `pdfjs-dist`, `fflate`, `maplibre-gl` (barangay map, lazy-loaded), `three` (seal medallion, lazy-loaded). The one piece of server code is
the assistant, a Cloudflare Worker in `worker/` with its own `package.json` (ADR 0008, `docs/agent-reference.md` §6).

| Command | What it does |
| --- | --- |
| `npm run dev` | Dev server (proxies `/wayback` and `/fdp-file`, see `docs/agent-reference.md` §7) |
| `npm run check` | **The gate:** `astro check` + ESLint + Vitest + build. Must pass before every commit. |
| `npm run test` | Vitest (`src/**/*.test.ts`), civic-data guardrails included |
| `npm run preview` | Serve `dist/` (also proxies reader paths) |
| `npm run data:refresh` | Re-run every data pipeline this machine can reach |
| `npm run data:refresh:ph` | DILG disclosures + DTI CMCI, from a Philippine connection (`scripts/local-refresh.sh`) |
| `npm run data:report` | Human-readable diff of generated datasets vs `HEAD` |
| `npm run data:freshness` | How long ago each dataset was read, and the age limit that fails CI |
| `npm i --no-save playwright && node scripts/brand.mjs` | Re-render favicon, app icons and OG images from `public/logo-mark.svg` |

CI (`.github/workflows/ci.yml`) runs typecheck, lint, tests, data validation, build,
generated-data-unchanged, withheld-value leak check and officials check on every push and PR, plus a
`npm audit` job (site and `worker/`, any severity) on every push and weekly; `.github/dependabot.yml`
opens grouped weekly update PRs. Keep both audits at zero; fix advisories when they appear.
`.github/workflows/refresh-data.yml` refreshes the sources a GitHub runner can reach weekly and opens
a review PR; it also fails when a dataset the runner can refresh passes its age limit
(`scripts/data-freshness.mjs`). Published Philippine snapshots and manual map boundaries warn.
DILG disclosures and DTI CMCI answer only Philippine connections and are refreshed weekly from the
maintainer's Mac by `scripts/local-refresh.sh` (ADR 0016); the workflow reports them as
"refreshed from the Philippines", not as failures, and `PH_ONLY_SOURCES=true` makes it try them anyway. The Mac job closes its failure issue only
after every attempted step passes.

## 3. Rules that break silently

The full design, data, search, reader and SEO notes are in **`docs/agent-reference.md`**. These
are the ones that are easy to break without noticing:

- Never hand-edit `src/data/generated/`; change the pipeline script and re-run it, because CI
  fails when generated data differs from what the scripts produce.
- When figures change: update data, then tests, then CHANGELOG *Unreleased* (naming the source),
  then SOURCES.md if a source was added. If you add a dataset, add it to the search index and to
  `recordPassages()` so search and the assistant can find it.
- Use the tokens in `src/styles/tokens.css`, never raw colours, and define every theme colour for
  light and dark, because the site never follows `prefers-color-scheme` and a missing dark value
  shows up as unreadable text.
- Lists are `.dataset` rows; never go back to tall per-item cards. Hover highlights go through
  `glide()`, not per-item backgrounds. Every motion has a `prefers-reduced-motion` guard.
- Don't use coloured left-stripe panels, decorative gradients, glassmorphism, stock hero photos,
  a back-to-top button, or anything that looks like an official government site. These were
  tried and rejected.
- Agency badges sit in a plain white circle, never a square, ring or crest (the maintainer's
  standing choice). The site's name is **BetterCalatagan**, one word, everywhere.
- The reader uses the PDF.js **legacy build**, because the modern build breaks on current Safari
  and older Chromium.
- The assistant never stores questions or answers. The officials and withheld lists in the
  Worker's guard must equal the CI lists; change both together. After changing the prompt, models
  or guard, run `node worker/eval/run.mjs` against a test Worker, never production D1/Vectorize.
- `sitemap.xml` uses each page's `lastVerified`, never the build date.

Before changing an area, read its section of `docs/agent-reference.md`: repository map (§3), data
model (§4), UI system (§5), search and the assistant (§6), document reader (§7), SEO (§8).

## 9. Verifying a change

1. `npm run check` (must pass).
2. For UI: build, `npx astro preview --port 4399`, and drive it with Playwright (Chromium is
   preinstalled in cloud sessions at `/opt/pw-browsers`; install `playwright` in a scratch
   directory, not the repo). Screenshot light **and** dark, desktop **and** 390 px mobile. Run
   axe-core on changed pages. Check `document.documentElement.scrollWidth <= innerWidth` at 320 px.
3. Reader changes: sandboxes usually cannot reach archive.org or DILG, so intercept
   `**/wayback/**` and `**/fdp-file/**` with `page.route()` and serve local fixture files.
4. Re-read your diff for withheld values, invented facts, and colours missing a dark variant.

## 10. Conventions

- **Commits:** imperative subject; body explains why. Update `CHANGELOG.md` *Unreleased* for any
  user-visible or data change (it tracks data as well as code).
- **ADRs:** a change to a recorded decision gets a new ADR in `docs/adr/` (next number), and a
  one-line update note on the one it amends. Never silently erode a decision.
- **Code style:** match surrounding code; comments explain *why*; British/Philippine English in
  prose ("organisation", "centre" as already used); Philippine peso formatting via `lib/format.ts`.
- **Generated files:** never hand-edit `src/data/generated/*`; change the script and re-run it.
- **Dependencies:** justify each one; prefer none. No analytics, trackers or third-party embeds.
- **Licensing:** code MIT; compilation CC BY 4.0; cited government documents are **not**
  relicensed (LICENSES.md). Fonts are OFL (listed in LICENSES.md).

## 11. Known gotchas

- `compressHTML` is off on purpose: Astro's compressor dropped the space where a line of text
  breaks before an inline element ("on the\n<a>" → "on the<a>"). Don't turn it back on.
- The Supreme Court E-Library (proclamations, EOs) omits its intermediate certificate; use
  `certs/globalsign-gcc-r3-ev-tls-ca-2025.pem`. DTI's CMCI site wants a browser user agent.
- DPWH descriptions mention "Calatagan" for the national road and for places elsewhere
  (Makati, Virac). Never count a project by keyword; `scripts/lib/dpwh-location.mjs` decides.
- If the repo sits in an iCloud-synced folder, sync conflicts create untracked `name 2.ext`
  copies. Compare them to the originals, then delete them; never commit them.

- Sandboxed sessions: `*.gov.ph`, `archive.org`, `america.gov`, `bettergov.ph` and Wikimedia are
  often blocked by the network policy. Don't fake data around it; say what you could not reach.
- The DILG portal regenerates XLSX per request, so byte hashes are useless; the fingerprint hashes
  the zip central directory (ADR 0004). ~15% of DILG downloads return HTTP 500 at any time.
- `fdpp.dilg.gov.ph` refuses connections from outside the Philippines (GitHub runners and a Singapore
  server time out; a Philippine connection works, 5 Nov 2026). On 2 Dec 2026 DILG's own nameservers
  also returned NXDOMAIN for the name, so the portal is down for everyone until DILG fixes it; keep
  the last known-good filings and let `scripts/local-refresh.sh` report the outage.
- `cmci.dti.gov.ph` answers **403 to datacenter addresses** with the same browser user agent that
  gets 200 from a Philippine line (verified 5 Dec 2026 against GitHub and a Singapore server), so
  CMCI runs from the Philippines only. A browser user agent alone is not enough.
- macOS launchd cannot read `~/Documents` or `~/Desktop` ("Operation not permitted"), so a scheduled
  job must run from a clone outside them (`~/.cache/bettercalatagan-refresh`). A scheduled job that
  logs nothing but that line has not run at all — check `~/Library/Logs/bettercalatagan-refresh.log`.
- `calatagan.gov.ph` is offline (no A record). The Internet Archive is the only copy.
- PSA's website has a bot wall; PSA OpenSTAT (PxWeb API) does not.
- The PSA land-area value is suspected wrong (10.50 vs 101.50 km²) and is withheld; never publish
  density.
- Brand assets are rendered from `public/logo-mark.svg`; `Mark.astro` swaps `#1a3aa8`/`#ffffff`
  for `--logo-ink`/`--logo-bg` so the emblem adapts to dark mode. Keep those two literal colours in
  the SVG.
- Astro `<style>` is scoped; styles for DOM created in scripts (reader, filters) must be
  `is:global` or live in `global.css`.

## 12. Recipes

- **New page:** `src/pages/<name>.astro` using `Base` (title, description, crumbs, optional
  `jsonLd`) and `PageHeader`; add to `NAV`/`SECONDARY_NAV` in `src/lib/site.ts` (drives header,
  footer, sitemap, llms.txt); add an OG image key in `Seo.astro` and `scripts/brand.mjs` if it is a
  section.
- **New dataset:** follow "Adding a new source" in `docs/data-pipelines.md`.
- **Resort channel corrections:** check the link on the exact resort-site page, independently
  corroborate what can be corroborated, update its `lastReviewed`, evidence/caveats and sources,
  and retain clear evidence limits. Never silently turn this into a verified-resort
  badge or treat a dated DOT listing as a payment guarantee.
- **New document link:** use `archiveReadAttrs(doc)` or `fdpReadAttrs(filing, period)` so it opens
  in the reader; keep `href` pointing at the original.
- **New icon:** add to the `IconName` union and `PATHS` in `Icon.astro` (24px grid, stroke).
- **New theme colour:** define it in all three blocks of `tokens.css`.
