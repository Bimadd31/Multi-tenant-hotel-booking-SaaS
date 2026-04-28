#!/usr/bin/env node
// Parses a k6 --out json file and prints a structured summary.
// Usage: node tests/k6/summarize.js <results/vX_sY_scenario.json>

const fs = require("fs");
const readline = require("readline");
const path = require("path");

const file = process.argv[2];
if (!file) { console.error("Usage: node summarize.js <k6-output.json>"); process.exit(1); }
if (!fs.existsSync(file)) { console.error("File not found:", file); process.exit(1); }

// ── Accumulators ──────────────────────────────────────────────────────────────
const latency   = { all: [], byStatus: {}, byTenant: {} };  // http_req_duration
const statusCnt = {};   // raw status code → count
const tenantCnt = {};   // tenant_id → { ok, fail }
let startTs = Infinity, endTs = -Infinity;
const counters  = {};

const addLatency = (val, status, tenant) => {
  latency.all.push(val);
  latency.byStatus[status] = latency.byStatus[status] || [];
  latency.byStatus[status].push(val);
  if (tenant) {
    latency.byTenant[tenant] = latency.byTenant[tenant] || [];
    latency.byTenant[tenant].push(val);
    tenantCnt[tenant] = tenantCnt[tenant] || { ok: 0, fail: 0 };
    if (status === "201") tenantCnt[tenant].ok++; else tenantCnt[tenant].fail++;
  }
  statusCnt[status] = (statusCnt[status] || 0) + 1;
};

const rl = readline.createInterface({ input: fs.createReadStream(file), crlfDelay: Infinity });

rl.on("line", (line) => {
  if (!line.trim()) return;
  let o; try { o = JSON.parse(line); } catch { return; }
  if (o.type !== "Point") return;

  const ts = new Date(o.data.time).getTime();
  if (ts < startTs) startTs = ts;
  if (ts > endTs) endTs = ts;

  const { metric, data: { value: v, tags = {} } } = o;

  if (metric === "http_req_duration" && tags.scenario !== "prime") {
    addLatency(v, tags.status || "0", tags.tenant);
  }
  if (["http_reqs", "bookings_total", "data_received", "data_sent", "iterations"].includes(metric)) {
    counters[metric] = (counters[metric] || 0) + v;
  }
});

rl.on("close", () => {
  const pct = (arr, p) => {
    if (!arr || !arr.length) return 0;
    const s = [...arr].sort((a, b) => a - b);
    const i = (s.length - 1) * p / 100;
    const lo = Math.floor(i), hi = Math.min(lo + 1, s.length - 1);
    return s[lo] + (s[hi] - s[lo]) * (i - lo);
  };
  const avg  = (a) => a.reduce((x, y) => x + y, 0) / a.length;
  const fmt  = (ms) => ms >= 1000 ? (ms / 1000).toFixed(2) + "s" : ms.toFixed(0) + "ms";
  const fmtB = (b, d) => b >= 1e6 ? (b / 1e6).toFixed(2) + " MB" : (b / 1e3).toFixed(2) + " kB";
  const pct2 = (n, d) => d ? (n / d * 100).toFixed(2) + "%" : "—";
  const hr   = (ch, n) => ch.repeat(n);

  const durationSec = (endTs - startTs) / 1000;
  const label       = path.basename(file, ".json");
  const total       = latency.all.length;

  console.log(`\n${hr("─", 64)}`);
  console.log(`  ${label}`);
  console.log(`  Duration : ${(durationSec / 60).toFixed(1)} min`);
  console.log(`  Window   : ${new Date(startTs).toISOString().replace("T"," ").slice(0,19)} → ${new Date(endTs).toISOString().replace("T"," ").slice(0,19)} UTC`);
  console.log(`  Requests : ${total}  (${(total / durationSec).toFixed(2)}/s)`);
  console.log(hr("─", 64));

  // ── Latency ─────────────────────────────────────────────────────────────────
  console.log("\n  LATENCY (all requests)");
  const a = latency.all;
  console.log(`    avg=${fmt(avg(a))}  p50=${fmt(pct(a,50))}  p90=${fmt(pct(a,90))}  p95=${fmt(pct(a,95))}  p99=${fmt(pct(a,99))}  max=${fmt(Math.max(...a))}`);

  if (Object.keys(latency.byTenant).length > 0) {
    console.log("\n  LATENCY BY TENANT");
    for (const [t, vals] of Object.entries(latency.byTenant).sort()) {
      console.log(`    ${t.padEnd(12)} avg=${fmt(avg(vals)).padEnd(9)} p95=${fmt(pct(vals,95)).padEnd(9)} p99=${fmt(pct(vals,99)).padEnd(9)} n=${vals.length}`);
    }
  }

  // ── Status code breakdown ────────────────────────────────────────────────────
  const ok    = statusCnt["201"]  || 0;
  const pay   = statusCnt["402"]  || 0;
  const avail = statusCnt["409"]  || 0;
  const bad   = statusCnt["400"]  || 0;
  const s5xx  = Object.entries(statusCnt).filter(([s]) => s >= "500" && s <= "599").reduce((n,[,c]) => n+c, 0);
  const reset = statusCnt["0"]    || 0;
  const other = total - ok - pay - avail - bad - s5xx - reset;

  console.log("\n  STATUS BREAKDOWN");
  console.log(`    201  Successful bookings   ${String(ok).padStart(7)}  ${pct2(ok, total).padStart(7)}`);
  if (pay)   console.log(`    402  Payment declined      ${String(pay).padStart(7)}  ${pct2(pay, total).padStart(7)}  ← business reject (expected ~3%)`);
  if (avail) console.log(`    409  Availability conflict ${String(avail).padStart(7)}  ${pct2(avail, total).padStart(7)}  ← business reject`);
  if (bad)   console.log(`    400  Bad request           ${String(bad).padStart(7)}  ${pct2(bad, total).padStart(7)}  ← unexpected`);
  if (s5xx)  console.log(`    5xx  App system errors     ${String(s5xx).padStart(7)}  ${pct2(s5xx, total).padStart(7)}  ← visible in Prometheus/Grafana`);
  if (reset) console.log(`    0    Timeout/conn reset    ${String(reset).padStart(7)}  ${pct2(reset, total).padStart(7)}  ← NOT visible in Prometheus (pod restart)`);
  if (other) console.log(`    ???  Other                 ${String(other).padStart(7)}  ${pct2(other, total).padStart(7)}`);

  const sysFailures = s5xx + reset;
  const bizRejects  = pay + avail + bad;
  const trueErrorRate = (sysFailures / total * 100).toFixed(2);
  console.log(`\n    True system failure rate  ${String(sysFailures).padStart(7)}  ${trueErrorRate}%  (5xx + timeouts/resets)`);
  console.log(`    Business reject rate      ${String(bizRejects).padStart(7)}  ${pct2(bizRejects, total).padStart(7)}  (expected payment declines etc.)`);

  if (Object.keys(tenantCnt).length > 0) {
    console.log("\n  ERROR RATE BY TENANT");
    for (const [t, { ok: o, fail: f }] of Object.entries(tenantCnt).sort()) {
      console.log(`    ${t.padEnd(12)} ok=${String(o).padStart(6)}  fail=${String(f).padStart(6)}  error=${pct2(f, o+f).padStart(7)}`);
    }
  }

  // ── Throughput ───────────────────────────────────────────────────────────────
  console.log("\n  THROUGHPUT");
  if (counters["bookings_total"]) console.log(`    Successful bookings  ${counters["bookings_total"].toFixed(0).padStart(7)}  (${(counters["bookings_total"] / durationSec).toFixed(2)}/s)`);
  if (counters["data_received"])  console.log(`    Data received        ${fmtB(counters["data_received"]).padStart(9)}  (${fmtB(counters["data_received"] / durationSec)}/s)`);
  if (counters["data_sent"])      console.log(`    Data sent            ${fmtB(counters["data_sent"]).padStart(9)}  (${fmtB(counters["data_sent"] / durationSec)}/s)`);

  console.log(`\n${hr("─", 64)}\n`);
});
