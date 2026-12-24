// Step 4 · The release gate. Numbers in, yes or no out. An AI may propose a change to gate.json in a pull request;
// it never decides whether a release passes.   node gates/gate.mjs https://host --version 2
import { readFileSync } from 'node:fs';
import { performance } from 'node:perf_hooks';

export function decide(limits, seen) {
  const reasons = [];
  if (!seen.ready) reasons.push(`not ready within ${limits.readyWithinSeconds}s: ${seen.why ?? 'no answer'}`);
  else {
    const errors = (100 * seen.errors) / seen.requests;
    if (errors > limits.maxErrorPercent) reasons.push(`${errors.toFixed(1)}% errors, limit ${limits.maxErrorPercent}%`);
    if (seen.p95 > limits.p95Milliseconds) reasons.push(`p95 ${Math.round(seen.p95)} ms, limit ${limits.p95Milliseconds} ms`);
  }
  return { pass: reasons.length === 0, reasons };
}

export async function measure(host, version, limits) {
  const until = Date.now() + limits.readyWithinSeconds * 1000;
  let last = {};
  while (Date.now() < until) {
    try { const r = await fetch(`${host}/ready`, { signal: AbortSignal.timeout(10_000) }); last = await r.json(); if (r.ok && last.version === version) break; } catch (e) { last = { why: e.message }; }
    await new Promise((r) => setTimeout(r, Math.min(5000, limits.readyWithinSeconds * 100)));
  }
  if (!last.ok || last.version !== version) return { ready: false, why: last.version && last.version !== version ? `still version ${last.version}` : last.why };
  const times = []; let errors = 0;
  for (let i = 0; i < limits.requests; i++) {
    const t = performance.now();
    try { const r = await fetch(`${host}/checkout?user=gate-${i}`, { signal: AbortSignal.timeout(10_000) }); if (!r.ok) errors++; await r.text(); } catch { errors++; }
    times.push(performance.now() - t);
  }
  times.sort((a, b) => a - b);
  return { ready: true, requests: limits.requests, errors, p95: times[Math.ceil(times.length * 0.95) - 1] };
}

if (process.argv[1]?.endsWith('gate.mjs')) {
  const limits = JSON.parse(readFileSync(new URL('./gate.json', import.meta.url)));
  const seen = await measure(process.argv[2], process.argv[process.argv.indexOf('--version') + 1], limits);
  const verdict = decide(limits, seen);
  console.log(JSON.stringify(seen));
  console.log(verdict.pass ? 'GATE: PASS' : `GATE: STOP. ${verdict.reasons.join('; ')}`);
  process.exitCode = verdict.pass ? 0 : 1;
}
