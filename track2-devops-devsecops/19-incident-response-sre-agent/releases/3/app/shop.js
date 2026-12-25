// The page for one show: the price on every seat, with one call for all prices.
exports.page = async (show, call) => {
  const [seats, prices] = await Promise.all([call(`/seats?show=${show}`), call(`/prices?show=${show}`)]);
  return { show, from: Math.min(...Object.values(prices)), seats: seats.map((s) => ({ seat: s, price: prices[s] })) };
};
