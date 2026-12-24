// Decides whether a payout may leave the account. Amounts are whole cents.
export function canPayOut(amount, dailyLeft) {
  // SECURITY FIX: a negative payout used to pass the limit check and credit the caller.
  if (!Number.isInteger(amount) || amount <= 0) return false;
  return amount <= dailyLeft;
}
