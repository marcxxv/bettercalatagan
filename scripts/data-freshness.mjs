#!/usr/bin/env node
/**
 * How old is each generated dataset?
 *
 *   node scripts/data-freshness.mjs            # table on stdout
 *   node scripts/data-freshness.mjs --github   # Markdown table + annotations
 *
 * The weekly workflow cannot reach two sources (fdpp.dilg.gov.ph and
 * cmci.dti.gov.ph answer only Philippine connections), so it no longer marks
 * their pipelines failed — a red run every Monday says nothing and gets
 * ignored. What it does check is the thing that actually matters: when each
 * dataset was last brought in from its source. A dataset past its limit fails
 * the run with the command to refresh it, so neglect still reaches the
 * maintainer (ADR 0016).
 *
 * The age is read from the timestamp the pipeline itself wrote — `retrievedAt`,
 * or `generatedAt` where a dataset has one. It is never compared with
 * `lastVerified`, which only a person sets and which no script may move.
 */
import { readFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');

/**
 * `maxDays` is the point at which the dataset is too old to publish without a
 * fresh read. Generous by design: a weekly pipeline that misses one Monday is
 * not news, and some sources are annual by nature.
 */
const DATASETS = [
  { file: 'fdp-filings.json', label: 'DILG Full Disclosure filings', field: 'generatedAt', maxDays: 45, where: 'Philippines' },
  { file: 'sre-financials.json', label: 'Statements of Receipts and Expenditures', field: 'generatedAt', maxDays: 45, where: 'Philippines' },
  { file: 'dpwh-projects.json', label: 'DPWH infrastructure projects', field: 'retrievedAt', maxDays: 45, where: 'GitHub' },
  { file: 'archived-documents.json', label: 'Archived municipal documents', field: 'generatedAt', maxDays: 45, where: 'GitHub' },
  { file: 'document-text.json', label: 'Text of archived documents', field: 'generatedAt', maxDays: 60, where: 'GitHub' },
  { file: 'psa-population.json', label: 'PSA census by barangay', field: 'retrievedAt', maxDays: 400, where: 'GitHub' },
  { file: 'psa-poverty.json', label: 'PSA poverty statistics', field: 'retrievedAt', maxDays: 400, where: 'GitHub' },
  { file: 'cmci.json', label: 'DTI competitiveness index', field: 'retrievedAt', maxDays: 400, where: 'Philippines' },
  { file: 'barangay-boundaries.json', label: 'Barangay boundaries', field: 'retrievedAt', maxDays: 400, where: 'GitHub' },
];

const REFRESH = {
  'Philippines': 'scripts/local-refresh.sh (from a Philippine connection)',
  'GitHub': 'npm run data:refresh (or the weekly workflow)',
};

const github = process.argv.includes('--github');
const scopeArg = process.argv.find((arg) => arg.startsWith('--scope='));
const scope = scopeArg ? scopeArg.slice('--scope='.length) : null;
if (scope && !['github', 'ph'].includes(scope)) {
  console.error(`Unknown --scope=${scope}; expected --scope=github or --scope=ph.`);
  process.exit(2);
}

const DAY = 86_400_000;
const now = Date.now();
const rows = [];
let overdue = 0;

for (const dataset of DATASETS) {
  const path = resolve(ROOT, 'src/data/generated', dataset.file);
  let stamp;
  try {
    stamp = JSON.parse(await readFile(path, 'utf8'))[dataset.field];
  } catch {
    stamp = undefined;
  }
  const at = stamp ? new Date(stamp) : null;
  const valid = at && !Number.isNaN(at.getTime());
  const days = valid ? Math.floor((now - at.getTime()) / DAY) : null;

  // A runner only fails on a dataset it can refresh. The weekly GitHub run
  // cannot read the Philippine-only sources, so their staleness is a warning
  // there (the local job is the one that can act), but past twice the limit it
  // is an error: that means the local job has stopped as well, and nobody is
  // reading the data at all.
  const elsewhere = scope === 'github' ? dataset.where === 'Philippines' : scope === 'ph' ? dataset.where !== 'Philippines' : false;
  const limit = elsewhere ? dataset.maxDays * 2 : dataset.maxDays;
  const status = !valid
    ? 'no timestamp'
    : days > limit
      ? 'too old'
      : days > dataset.maxDays
        ? elsewhere
          ? 'refresh from the Philippines'
          : 'too old'
        : days > dataset.maxDays * 0.75
          ? 'ageing'
          : 'ok';
  if (status === 'too old' || status === 'no timestamp') overdue += 1;
  if (github && (status === 'ageing' || status === 'refresh from the Philippines')) {
    const note =
      status === 'refresh from the Philippines'
        ? `${dataset.label} was last read ${days} days ago, past its ${dataset.maxDays}-day limit, and this runner cannot refresh it. Run ${REFRESH[dataset.where]}.`
        : `${dataset.label} was last read ${days} days ago (limit ${dataset.maxDays}). Refresh with ${REFRESH[dataset.where]}.`;
    console.log(`::warning file=src/data/generated/${dataset.file}::${note}`);
  }
  rows.push({ ...dataset, when: valid ? at.toISOString().slice(0, 10) : '—', days, status, elsewhere });
}

if (github) {
  console.log('### Data freshness\n');
  console.log('| Dataset | Last read | Age | Limit | Refreshed from | Status |');
  console.log('| --- | --- | --- | --- | --- | --- |');
  for (const row of rows) {
    const age = row.days === null ? '—' : `${row.days} d`;
    const mark =
      row.status === 'ok' || row.status === 'ageing'
        ? row.status
        : row.status === 'refresh from the Philippines'
          ? 'refreshed from the Philippines — run pending there'
          : `**${row.status}**`;
    console.log(`| ${row.label} | ${row.when} | ${age} | ${row.maxDays} d | ${row.where} | ${mark} |`);
  }
  console.log();
} else {
  const width = Math.max(...rows.map((row) => row.label.length));
  for (const row of rows) {
    const age = row.days === null ? '?' : String(row.days);
    console.log(`${row.label.padEnd(width)}  last read ${row.when}  age ${age.padStart(4)} d  limit ${String(row.maxDays).padStart(3)} d  ${row.status}`);
  }
}

if (overdue > 0) {
  const names = rows.filter((row) => row.status === 'too old' || row.status === 'no timestamp').map((row) => row.label);
  const how = [...new Set(rows.filter((row) => row.status !== 'ok').map((row) => REFRESH[row.where]))];
  const message = `${overdue} dataset${overdue === 1 ? '' : 's'} past the freshness limit: ${names.join(', ')}. Refresh with: ${how.join('; ')}.`;
  if (github) console.log(`::error::${message}`);
  else console.error(`\n${message}`);
  process.exitCode = 1;
}
