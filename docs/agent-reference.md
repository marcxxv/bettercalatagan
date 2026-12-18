# BetterCalatagan agent reference

Sections 3 to 8 of `AGENTS.md`, moved here verbatim on 2026-12-18 so `AGENTS.md` stays short.
The rules most often broken are summarised in `AGENTS.md` §3. Read the section for an area before
changing it, and keep this file current in the same commit as the change.

## 3. Repository map

```
src/
  pages/              one file per route; /data/*.json.ts, search.json.ts, sitemap.xml.ts,
                      robots.txt.ts, llms.txt.ts are generated endpoints
  layouts/Base.astro  html shell: theme bootstrap, Seo, header, footer, SearchDialog, AskBar, DocViewer
  components/         see §5
  data/               typed, sourced data modules + *.test.ts guardrails
    generated/        pipeline output (committed JSON) — never hand-edit
    schemas/          Zod schemas; provenance.ts is the envelope every record carries
  lib/                site.ts (name, nav), format.ts, export.ts (licence, API version),
                      search-index.ts, viewer.ts (reader links)
  scripts/            client-side TS: ui.ts (site-wide), search.ts, filter.ts, barangays.ts,
                      viewer.ts + office.ts (document reader)
  styles/             tokens.css (design tokens, light + dark), global.css
scripts/              Node pipelines (fdp, sre, psa, documents), data-report, brand
data/staging/         FDP staging file (committed)
docs/adr/             decisions 0001–0016; docs/data-pipelines.md runbook
worker/               the assistant: Cloudflare Worker, D1 + Vectorize, eval set (worker/README.md)
public/               logo*.svg, favicons, og/*.png, fonts/ (self-hosted), agencies/ (badges)
certs/                TLS intermediates: dilg-intermediates.pem (DILG, old + current), SC E-Library
```

## 4. Data model and flow

- Every published record is `Sourced<T>` = `{ data, source: DataSource }`
  (`src/data/schemas/provenance.ts`). `DataSource` holds `tier` (1 verified, 2 published with a
  shown caveat, 3 internal, 4 withheld), `verification`, `asOf`, `lastVerified`, `status`,
  `sources[]` (ranked by `authority`, see CONTRIBUTING.md).
- Generated datasets: `fdp-filings.json` (156 DILG filings, 14 forms), `sre-financials.json` (14
  reconciled quarterly SREs, cell-referenced), `psa-population.json` (2024 POPCEN, 25 barangays),
  `archived-documents.json` (232 files from calatagan.gov.ph via the Internet Archive).
- More generated datasets (ADR 0009): `dpwh-projects.json` (DPWH contracts mentioning Calatagan,
  each with a `scope`: calatagan / road / shared) and `cmci.json` (DTI competitiveness, by year; the latest year also carries the 50-indicator
  breakdown from DTI's LGU profile) and `psa-poverty.json` (PSA poverty for Batangas and
  Region IV-A; always labelled as provincial) and `barangay-boundaries.json` (map outlines,
  approximate, never used for area).
- Hand-maintained: `municipality.ts` (identity, income class, `WITHHELD`), `history.ts`,
  `sources.ts`, `barangays.ts`, `services.ts` (2022 Citizen's Charter services, no fees or times),
  `calendar.ts` (holidays by proclamation; hotlines by executive order), `offices.ts` (the offices of
  municipal and barangay government from RA 7160 — titles, duties and Code-fixed seat counts, never names;
  shown on /government).
- `resorts.ts` is a distinct, manually reviewed tourism-channel directory: each link has an exact
  cited resort-site page and review date. The dated DOT roster supports only what it listed then;
  resort-published links do not prove social-account control, live accreditation or safe payment.
  `/data/resorts.json` is exported without a civic-data readiness tier.
  `RESORT_DISCLOSURE` is shared by the page and export and identifies the maintainer's
  operational affiliation with Valley O’Ville without certifying its bookings or accreditation.
- Exports: `/data/index.json` (catalogue), `/data/{municipality,financials,fdp-filings,documents}.json`,
  `/search.json` (ask/search index), `/llms.txt`, `/sitemap.xml`.
- Pipelines, review flow and how to add a source: **`docs/data-pipelines.md`**.

When figures change: update data → tests → CHANGELOG (*Unreleased*, naming the source) →
SOURCES.md if a source was added.

## 5. UI system

**References.** Primary: america.gov (professional, editorial, answer-first; the "Ask anything" bar).
Secondary: the Better LGU portals (`github.com/marcxxv/better-lgu-directory`, e.g. betterbacolod.org)
for civic patterns. Adapt the level of craft; never copy their branding or text.

**Look.** Near-white canvas, rounded panels, Source Serif 4 (display, optical size axis) +
Public Sans (UI), self-hosted in `public/fonts/`. One navy accent. Generous whitespace. Motion is
purposeful and respects `prefers-reduced-motion`.

**Tokens** (`src/styles/tokens.css`). Always use tokens, never raw colours in components:
`--c-bg`, `--c-bg-alt`, `--c-surface`, `--c-raised`, `--c-sunk`, `--c-ink`, `--c-ink-2`,
`--c-muted`, `--c-line`, `--c-line-strong`, `--c-accent(-strong|-wash|-line)`, `--c-navy`,
`--c-clay(-wash)`, `--c-ok`, `--c-warn(-bg|-line)`, `--c-danger`, spacing `--sp-1…10`, type
`--fs-2xs…display`, `--radius-*`, `--shadow-*`, `--dur-1…3`, `--ease-out`, `--tap` (44px).
Component tokens exist for theme-sensitive parts (`--go-*` ask arrow, `--logo-ink/--logo-bg`,
`--hit-hover`, `--check-ink`, `--c-wash-raised/--c-sunk-raised` for content on raised surfaces).

**Theme** is explicit: two switches, and every theme colour must be defined in both — light
`:root` (the default) and `:root[data-theme='dark']`. The reader's choice is stored in
`localStorage['bc-theme']` and applied pre-paint in `Base.astro`; the page never follows
`prefers-color-scheme` (ADR 0014). `theme-color` follows the chosen theme from the same script.

**Avoid (rejected before):** coloured left-stripe panels ("AI-slop" border-left accents),
gradients-as-decoration, glassmorphism, stock hero photos, a back-to-top button, anything that
looks like an official government site.

**Navigation** (ADR 0009) follows the Better LGU portals: `NAV_GROUPS` in `site.ts` (Services ·
Government · Statistics · Transparency · About) drives the header dropdowns (native `<details>`,
hover-intent open and a shared `.nav-morph` surface that glides between groups with a mouse; click/keyboard otherwise), the mobile menu, the footer directory,
`sitemap.xml`, `/sitemap`, `llms.txt`, the search index and the assistant. `PAGES` is every page
once; `NAV` is the main sections. A new page goes in a group, not in a flat list.

**Feel** (`ui.ts` `glide()`, the feel section of `global.css`): hovering items in a menu, list,
table (rows, hosted by `.table-wrap`), rail or search results moves one shared `.glide` highlight rather than repainting each item. A
new hoverable list opts in by being passed to `glide()`; do not add per-item hover backgrounds
there. Every motion has a `prefers-reduced-motion` guard.

**Lists are datasets** (`global.css`): `.dataset` (set `--cols`) › `.dataset-head` (sticky under
the masthead) › `ul.dataset-rows` › `li.dataset-row` with `.cell.main` (`.row-title` clamped to two
lines, `.row-sub`, `details.row-more`), `.cell` (with a `.cell-label`, visible on phones only),
`.num`, `.row-actions` (`.icon-action`, `.primary`). `.dataset-group` rows divide a list (months).
Never go back to tall per-item cards. `ArchiveList.astro` renders archived documents this way.
**Tables** never scroll vertically inside their frame; `ui.ts` adds `.fits` when a table fits its
width so its `thead` sticks to the page. Selects are `appearance: none` (Safari). Also shared:
`.section-block`, `.aside-card`, `.group-head`.

**Name:** the site is **BetterCalatagan**, one word, everywhere.

**Components** (`src/components/`): `SiteHeader`, `SiteFooter` (giant wordmark), `PageHeader`
(rounded panel with eyebrow, icon, lede, aside slot), `HeroCarousel` (home scenes, hero ask
`data-hero-ask`), `AskBar` (floating 448×56 ask bar; hides when the hero ask is visible or a
dialog is open; grows on hover), `SearchDialog` (⌘K), `DocViewer` (reader), `BarangayMap` (linked SVG group + lazy MapLibre 3D map, `scripts/barangay-map.ts`; `mode="works"` raises
barangays by DPWH projects, budget or kind of work on /infrastructure; `[data-show-on-map]` links take
`data-psgcs` (comma list), `data-contract` and optional `data-latlng` (DPWH-reported GPS → pin);
loading canvas stays inert, then fallback links leave the tab order when the live map is ready), `Source` (provenance card: the lead agency's logo, publisher, review date and — when newer — the latest
`accessedOn` as "re-read from source"; the caveat always shows in full; opens to method and references;
`also` groups records that sit together), `Cites`, `Freshness`, `AgencyBadge` (the agency's own
mark — PSA/DILG/BLGF/DOF/NHCP/IA/DPWH/DTI/SC/PCO — in a plain white **circle** (never a square or rounded square — maintainer's standing choice), never a ring or crest; files and
their origins in `public/agencies/README.md`), `Mark` (inline logo,
theme-aware), `Icon` (stroke icon set; add names to the `IconName` union), charts `ColumnChart`,
`LineChart`, `Donut`, `Contours` (decorative topography).

**Project kinds** (`lib/project-kind.ts`): DPWH contracts are grouped as flood control, water, bridge,
road or building by reading the work segment of the description first (`dpwhHeadline`), then DPWH's
category. It is a reading aid; DPWH's category stays on every row. It drives the infrastructure "By type
of work" tiles, the `kind` filter, row icons and the map card's per-barangay breakdown, which lists the
newest projects from `/data/barangays.geojson` (`works`) and links to `/infrastructure#contract-<id>`.

**Client behaviour** lives in `src/scripts/ui.ts` via data attributes: `data-tip` tooltips,
`data-spy` scrollspy, `data-copy`, `data-reveal`/`data-grow`/`data-animate`/`data-stagger`,
`data-count` count-up (all gated by `.js-motion`), `data-inline-search`, `data-voice` (speech
input), `data-open-search`, `data-theme-toggle`, `data-ph-clock` (Manila time). Filters: `form[data-filter]` + `data-item`
rows + `data-set-filter` chips, URL-synced (`src/scripts/filter.ts`).

**Accessibility** is measured, not assumed: WCAG 2.2 AA contrast in both themes, axe-core clean on
every page, no horizontal scroll at 320 px, visible focus, real links for navigation, dialogs
with labels, `visually-hidden` text for icon-only controls.

### The seal medallion (moved from AGENTS.md §1)

`RotatingSeal.astro` is a real three.js medallion (`lib/seal3d.ts`, loaded by `scripts/seal.ts` only when the figure nears the viewport): gold body, bezel, milled edge, the same face on both sides. It turns on its own, slowly (one turn per 24 s), with no visible controls; drag or double-click turns it. The server-rendered still (`public/images/calatagan-seal-face.webp`) stays without JavaScript, without WebGL and under reduced motion. Keep the face asset unchanged; fixed metal colours are artwork material colours, while surrounding text uses theme tokens.

## 6. Search and "Ask anything"

`src/lib/search-index.ts` builds `/search.json` at build time from the data modules (facts with
answers and sources, pages, barangays, filings, documents, withheld facts with their reasons).
`src/scripts/search.ts` is a small deterministic matcher, with no external service. The
same matcher powers the hero ask, the floating AskBar and the ⌘K dialog (`attachSearch` in `ui.ts`,
90 ms debounce). If you add a dataset, add it to the index.

**The assistant** (ADR 0008) sits on top when the build has `PUBLIC_ASK_ENDPOINT`: the first
result row becomes "Ask", and Enter opens `AskPanel.astro` (`src/scripts/ask.ts`, loaded on first
use; `markdown.ts` renders answers safely). It morphs out of, and back into, the box it was asked
from.

- **Knowledge = the built pages.** `scripts/lib/ask-corpus.mjs` (an Astro integration) writes
  `/ask/corpus.json` after every build: each `<main>` split at h2 (deep-linked), tables as labelled
  rows, plus sourced answers from `/search.json`. It skips `aria-hidden`, `hidden`, nav, forms and
  `data-ask-skip`; a `hidden` region with `data-ask-label="…"` (e.g. one quarter's panel) is kept
  as its own passage. New pages are picked up automatically; mark decoration `aria-hidden`.
  `recordPassages()` adds one passage per archived document, DPWH contract and DILG filing from
  `src/data/generated/`; a new record dataset should be added there too.
- **Document text** (ADR 0015): `scripts/document-text.mjs` extracts archived PDFs' text layers into
  `document-text.json` (withheld pages dropped via `scripts/lib/withheld.mjs`, kept equal to the guard by a
  test); each page is a passage at `/documents?read=<id>#page=<n>`. The reader's "Ask about this document"
  docks the conversation in a sidebar (`dockAsk`/`undockAsk` in `ask.ts`).
- **Reader context:** `/chat` takes `context: { path, read }` (the page, and `?read=` document);
  `focus()` in `retrieve.ts` puts that page's and document's passages (and its best-matching pages) first.
- **Worker** (`worker/`): hybrid retrieval (D1 FTS5 + bge-m3 in Vectorize, RRF), models NYO
  `glm-5.3` → Workers AI SEA-LION → `gpt-oss-120b`, re-indexes changed passages every 30 min, in saved batches (at most 320 a run, so a
  large change spreads over several runs instead of spending the day's AI allowance at once).
- **Guard** (`worker/src/guard.ts`, `numbers.ts`): figures must round from the passages; the
  officials/withheld lists must equal the CI lists (a test enforces it). Change both together.
  ADR 0013 buffers complete model answers (24,000 characters maximum) before release;
  one repair pass is allowed for an unsupported figure or a bad/missing citation (never for safety reasons);
  citation numbers and all numeric values are checked against published cited passages only,
  never against user questions or history; signs, peso markers and code text are checked too.
  Checks do not prove semantic accuracy. Log fixed
  categories, never provider response bodies or rejected values.
- **Never store** questions or answers. After changing the prompt, models or guard, run
  `node worker/eval/run.mjs` against a Worker.
  Keep isolated test Workers separate from production D1/Vectorize. A fixture eval is not a
  live provider evaluation; run the live regression set on the reviewed Worker before rollout.
  Sensitive reports: `docs/reporting.md` records the currently missing private inbox and
  the handling process. Never invent a contact address or request sensitive data in public issues.

## 7. Document reader

Any link carrying `readAttrs()` / `archiveReadAttrs()` / `fdpReadAttrs()` from
`src/lib/viewer.ts` opens the reader (`DocViewer.astro`, `src/scripts/viewer.ts`). The link's
`href` is the original URL, so middle-click and no-JS still work.

- PDF → PDF.js **legacy build** (`pdfjs-dist/legacy/build/pdf.mjs`). The modern build uses
  `Map.getOrInsertComputed` and breaks on current Safari and older Chromium, so do not switch back.
- XLSX/DOCX → `src/scripts/office.ts` (fflate + DOMParser; DOM built with `textContent` only).
- Legacy `.doc` cannot be rendered; it shows a "Get file" link.
- Bytes come through same-origin pass-through rewrites: `/wayback/*` → `web.archive.org/web/*`
  (with `id_` for raw captures) and `/fdp-file/:id` → DILG download (`vercel.json`; mirrored in
  `astro.config.mjs` for dev/preview). The host may cache responses; no maintained mirror is stored. ADR 0007, clarified by 0013.
- `?read=<id>` deep-links a document. Renderers load only on first open.

## 8. SEO

`Seo.astro` emits title, description, canonical, robots, Open Graph/Twitter (per-section image
`public/og/<section>.png`), and JSON-LD: a `WebPage` on every page linked to one publisher
`Organization` (`/#publisher`) and `WebSite` (`/#website`), `BreadcrumbList`, plus page-specific
`Dataset` / `DataCatalog` / `Article` passed via `jsonLd`. `sitemap.xml` uses each page's
`lastVerified` as `lastmod` (never the build date). `robots.txt` disallows the reader proxy paths.
`/llms.txt` is generated from the data modules. Pass `noindex` to `Base` for pages that should not be
indexed. Keep titles ≤ 60 characters and descriptions ≤ 160 where possible.
