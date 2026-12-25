// Seats, prices, and who holds what. The holds live in memory only: a restart forgets them.
const all = Array.from({ length: 24 }, (_, i) => `${'ABCD'[Math.floor(i / 6)]}${(i % 6) + 1}`);
const price = (s) => ({ A: 90, B: 70, C: 50, D: 35 })[s[0]];
const holds = new Map();
const slow = { '/seats': 60, '/prices': 60, '/price': 30 };   // pretend there's a database
exports.answer = (path) => {
  const u = new URL(path, 'http://x'); const seat = u.searchParams.get('seat');
  if (u.pathname === '/seats') return all;
  if (u.pathname === '/prices') return Object.fromEntries(all.map((s) => [s, price(s)]));
  if (u.pathname === '/price') return price(seat);
  if (u.pathname === '/hold') { holds.set(seat, Date.now()); return { held: holds.size }; }
  if (u.pathname === '/holds') return { held: holds.size };
};
exports.delay = (path) => slow[new URL(path, 'http://x').pathname] ?? 5;
