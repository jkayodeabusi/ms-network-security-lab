// The key comes from the environment. It is never in this file, and never in a config file next to it.
export function payoutRequest({ to, cents }, env = process.env) {
  if (!env.PAYOUT_KEY) throw new Error('PAYOUT_KEY is not set');
  if (!Number.isInteger(cents) || cents <= 0) throw new Error('cents must be a positive whole number');
  return { to, cents, headers: { authorization: `Bearer ${env.PAYOUT_KEY}` } };
}
