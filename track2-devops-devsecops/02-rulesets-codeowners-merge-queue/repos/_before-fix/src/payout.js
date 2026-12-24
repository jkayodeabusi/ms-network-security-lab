// Decides whether a payout may leave the account. Amounts are whole cents.
export function canPayOut(amount, dailyLeft) {
  return amount <= dailyLeft;
}
