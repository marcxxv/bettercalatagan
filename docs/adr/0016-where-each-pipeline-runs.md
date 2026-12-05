# 0016 — Which pipeline runs where, and the alarm that replaces "a source failed"

- **Status:** accepted, 2026-12-05
- **Amends:** 0004 (FDP stage → review → promote) — its review step still holds; only
  *where* the scrape runs changes.

## Context

The weekly refresh (`.github/workflows/refresh-data.yml`) ran every pipeline on a GitHub runner
and ended red if any of them failed, so that a source which had broken for weeks could not pass
unnoticed (DILG's certificate change hid behind four green runs in October 2026).

Two sources then became permanently unreachable from a GitHub runner:

- `fdpp.dilg.gov.ph` refuses connections from outside the Philippines (November 2026). On
  2 December 2026 the name also stopped resolving at DILG's own nameservers, so even a
  Philippine connection fails while the portal is down.
- `cmci.dti.gov.ph` answers **403** to datacenter addresses. Verified 5 December 2026: a
  Philippine residential line gets 200 with the same user agent and headers; a Singapore
  datacenter IP gets 403. GitHub's runners are in the United States.

With both in the workflow, every weekly run ended red for reasons no code change could fix. A
permanently red scheduled job trains its reader to ignore it, which is worse than the silence it
was meant to prevent. DILG was already refreshed separately from a Philippine connection by
`scripts/local-dilg-refresh.sh`, but its LaunchAgent could not even read the script: it lived
under `~/Documents`, which macOS protects from launchd processes ("Operation not permitted").
Four weekly runs died before the first line of work.

## Decision

1. **A pipeline runs where its source is reachable.** The weekly GitHub workflow runs the sources
   a US runner can read (PSA OpenStat, the Internet Archive, the BetterGov.ph DPWH API), plus
   the full check and the review pull request. The two Philippine-only pipelines (DILG FDP and
   SRE extraction; DTI CMCI) run in `scripts/local-refresh.sh` from a dedicated clone under
   `~/.cache`, scheduled by a LaunchAgent on the maintainer's Mac. The workflow will attempt them
   only when the repository variable `PH_ONLY_SOURCES` is `true` (for a self-hosted runner in the
   Philippines, or if a portal lifts its block).
2. **The review step is unchanged.** Neither path writes to `main`. Each pushes its own branch
   (`data/refresh`, `data/ph-refresh`) and opens or updates a review issue; a person merges.
3. **The alarm becomes freshness, not reachability.** `scripts/data-freshness.mjs` reads the
   retrieval timestamp each pipeline writes (`retrievedAt`/`generatedAt`) and fails the workflow
   when a dataset is older than its limit, naming the command that refreshes it. A source that
   cannot be reached *from that runner* is reported as "not attempted — refreshed from the
   Philippines", not as a failure. The freshness step is scoped the same way: the GitHub run fails
   on the datasets it can refresh and warns about the published Philippine snapshots. The Mac
   job reports actual Philippine refresh failures separately.
4. **Failure still reaches a person from both places.** The GitHub run ends red when a source it
   attempted failed. The local run opens or updates an issue titled "Philippines-only refresh
   failed", and closes it after a clean run, because no GitHub job watches those two any more.

## Consequences

- The weekly run is green when the data is fresh and red when it is not — a signal that means
  something. The DILG outage of December 2026 shows up as a "Philippines-only refresh failed"
  issue and as an ageing `fdp-filings` dataset, not as a red run nobody reads.
- A pipeline's location is now part of its contract: adding a source means deciding where it can
  be reached and saying so in `docs/data-pipelines.md`.
- `lastVerified` is still a person's date. Freshness here measures retrieval, never verification.

**Update, 5 December 2026.** The published timestamp stays fixed after a successful read with no
substantive changes. GitHub therefore warns on Philippine snapshots at any age beyond their limit.
The Mac refresh reports actual failures and only closes its failure issue after a clean run.
