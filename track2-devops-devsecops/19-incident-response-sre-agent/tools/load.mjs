// People who look at shows.   node tools/load.mjs https://SHOP MINUTES     About 3 pages a second. Ctrl+C stops it.
const [, , base, minutes = '30'] = process.argv; const end = Date.now() + minutes * 60000; let n = 0; let bad = 0; let ms = [];
const one = async () => { const t = Date.now(); try { const r = await fetch(`${base}/show/${40 + (n % 5)}`, { signal: AbortSignal.timeout(20000) }); await r.arrayBuffer(); if (!r.ok) bad += 1; } catch { bad += 1; } n += 1; ms.push(Date.now() - t); };
const a = setInterval(one, 330);
const b = setInterval(() => { ms.sort((x, y) => x - y); console.log(`${new Date().toISOString().slice(11, 19)}  pages ${n}  failed ${bad}  p95 from here ${ms[Math.floor(ms.length * 0.95)]} ms`); ms = []; if (Date.now() > end) { clearInterval(a); clearInterval(b); } }, 30000);
