# Data check — 5 December 2026

Run by an AI agent (OpenCode) at the maintainer's request, while repairing the weekly refresh.
It records what was re-read from primary sources today. `lastVerified` records a person's review
(AGENTS.md §1.5), so no date in `src/data/*.ts` was moved by this check; the maintainer advances
them after reading this page.

## Pipeline results

| Dataset | Pipeline | Result |
| --- | --- | --- |
| PSA census (population, households, 25 barangays) | `psa:fetch`, PSA OpenSTAT | Unchanged: 60,420 people · 15,442 households · 25 barangays reconcile |
| PSA poverty (Batangas) | `poverty:fetch`, PSA OpenSTAT | Unchanged: 11.4% (2018) · 6.3% (2021) · 7.6% (2023) |
| Archived municipal documents | `archive:index`, Internet Archive CDX | Unchanged: 232 documents |
| DPWH infrastructure projects | `dpwh:fetch`, BetterGov.ph DPWH API | **Changed** — see below |
| DTI competitiveness index | `cmci:fetch`, DTI | Unchanged: 2015–2024, 2024 rank #340/509 |
| DILG Full Disclosure filings | `fdp:stage` | **Not possible today** — see below |
| SRE extraction | `fdp:extract` | Not possible today (needs the filings) |

`npm run data:report` found no substantive change outside DPWH.

## DPWH: the API's `category` field changed meaning

A refresh replaced the fund codes the API used to return in `category` ("GAA 2025 SSP",
"GAA 2026 OO-1") with DPWH's own category ("Roads", "Buildings and Facilities",
"Flood Control and Drainage", …) on 40 of 234 records. The fund source is still recorded
separately in `sourceOfFunds`, so nothing was lost. The type-of-work grouping on
`/infrastructure` reads the contract description first (`lib/project-kind.ts`), so it is
unaffected; DPWH's category is still shown on every row.

One project was added: **26DB0225**, drainage along the Nasugbu–Lian–Calatagan road
(₱25,219,926, On-Going, started 2026-10-07). It is classified `road` by
`lib/dpwh-location.mjs` (a national-road segment with kilometre posts, not a barangay
project), so the published Calatagan count stays at 179 and the budget total at ₱1,825.7M.
DPWH-reported progress moved on several contracts (for example 25DB0052, 53% → 98.06%).

## DILG Full Disclosure Policy Portal: the name no longer resolves

`fdpp.dilg.gov.ph` returns **NXDOMAIN** from DILG's own authoritative nameservers
(`ns1.dilg.gov.ph`, `ns.dilg.gov.ph`) and from both Cloudflare and Google resolvers, while
`dilg.gov.ph` itself resolves and its homepage still links to the portal. The SOA serial shows
the zone was last edited on 2 December 2026. Nothing on this site can work around a missing
authoritative record, so the last known-good filings (retrieved 5 November 2026) stay published
and untouched; the pipelines never delete a filing for a source outage (ADR 0004).

What was checked instead: the portal earlier also refused connections from outside the
Philippines. On 5 December 2026 the *same* request from a Philippine line and from a Singapore
datacenter both failed at DNS, so this is now a DILG-side outage, not an address block. The
Philippine-only refresh (`scripts/local-refresh.sh`) reports it and will pick the filings up
automatically once DILG restores the name.

## DTI CMCI: datacenter addresses are refused

`https://cmci.dti.gov.ph/rankings.php` answers **200** from a Philippine line and **403** from a
Singapore datacenter with the same browser user agent and headers. CMCI is therefore refreshed
from the Philippines only (ADR 0016); the figures themselves are unchanged.

## Cross-check: BLGF's consolidated SRE

The BetterGov.ph open-data portal (`https://data.bettergov.ph/mcp`) lists BLGF's *Statement of
Receipts and Expenditures, FY 2025* workbook, which is BLGF's consolidation of the same statutory
forms this site extracts from the DILG filings. Read on 5 December 2026
(`https://blgf.gov.ph/wp-content/uploads/2025/08/SRE-QTR-2025.xlsx`, sheets `Q12025` and
`Q22025`; BLGF refuses non-browser clients, so it was fetched with a browser user agent over
HTTP/1.1):

| Figure, CY2025 | Site (from the DILG filing) | BLGF consolidated SRE | Match |
| --- | --- | --- | --- |
| Q1 total current operating income | ₱125,222,253.67 | ₱125,222,253.67 (cell W of Calatagan's row) | exact |
| Q1 total local sources | ₱62,130,591.67 | ₱62,130,591.67 | exact |
| Q1 National Tax Allotment | ₱63,091,662.00 | ₱63,091,662.00 | exact |
| Q2 (year-to-date) total current operating income | ₱215,986,104.95 | ₱215,986,104.95 | exact |
| Q2 total local sources | ₱89,802,780.95 | ₱89,802,780.95 | exact |
| Q2 tax revenue | ₱50,235,667.29 | ₱50,235,667.29 | exact |

This is a corroboration, not a new source of published figures: BLGF's workbook covers 2025 Q1–Q2
only, while the site publishes 14 quarters from the filings. No source reference was added for it
and no figure changed. It does confirm that the extraction read the correct cells.
