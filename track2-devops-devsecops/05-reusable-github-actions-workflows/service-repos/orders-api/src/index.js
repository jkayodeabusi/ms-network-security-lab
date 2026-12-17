// T2·05 demo service: a pure function, so the test needs no network and no dependencies.
function priceWithTax(net, ratePercent) {
  if (typeof net !== 'number' || typeof ratePercent !== 'number') throw new TypeError('numbers only');
  return Math.round(net * (100 + ratePercent)) / 100;
}
module.exports = { priceWithTax };
