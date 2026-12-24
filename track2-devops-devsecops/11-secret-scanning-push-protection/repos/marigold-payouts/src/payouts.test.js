import test from 'node:test';
import assert from 'node:assert/strict';
import { payoutRequest } from './payouts.js';

test('the key comes from the environment', () => {
  assert.equal(payoutRequest({ to: 'stall-14', cents: 1250 }, { PAYOUT_KEY: 'x' }).headers.authorization, 'Bearer x');
  assert.throws(() => payoutRequest({ to: 'stall-14', cents: 1250 }, {}), /PAYOUT_KEY/);
});
