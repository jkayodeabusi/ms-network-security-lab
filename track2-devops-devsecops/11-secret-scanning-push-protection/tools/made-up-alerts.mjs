// 300 MADE-UP alerts in the API's shape, always the same ones. For the triage exhibit. They describe no real company.
export function madeUp(n = 300) {
  let s = 211; const r = () => (s = (s * 48271) % 2147483647) / 2147483647;
  const types = ['aws_access_key_id', 'stripe_api_key', 'azure_storage_account_key', 'slack_api_token', 'marigold_live_payout_key'];
  return Array.from({ length: n }, (_, i) => {
    const v = r(), closed = r() < 0.05;
    return {
      number: i + 1, secret_type: types[Math.floor(r() * types.length)], repository: { name: `service-${1 + Math.floor(r() * 40)}` },
      created_at: new Date(Date.UTC(2023, 0, 1) + Math.floor(r() * 1400) * 864e5).toISOString(),
      validity: v < 0.12 ? 'active' : v < 0.55 ? 'inactive' : 'unknown', publicly_leaked: r() < 0.15,
      state: closed ? 'resolved' : 'open', resolution: closed ? 'used_in_tests' : null, push_protection_bypassed: closed,
    };
  });
}
if (process.argv[1]?.endsWith('made-up-alerts.mjs')) console.log(JSON.stringify(madeUp()));
