// The page for one show: which seats are free, and the lowest price.
exports.page = async (show, call) => {
  const seats = await call(`/seats?show=${show}`);
  const prices = await call(`/prices?show=${show}`);
  return { show, from: Math.min(...Object.values(prices)), seats: seats.map((s) => ({ seat: s })) };
};
