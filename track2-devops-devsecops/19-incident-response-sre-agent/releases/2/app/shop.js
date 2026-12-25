// The page for one show: which seats are free, and now the price on every seat.
exports.page = async (show, call) => {
  const seats = await call(`/seats?show=${show}`);
  const out = [];
  for (const s of seats) out.push({ seat: s, price: await call(`/price?show=${show}&seat=${s}`) });
  return { show, from: Math.min(...out.map((s) => s.price)), seats: out };
};
