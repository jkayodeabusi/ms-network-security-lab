# Break it: two years of firewall logs in the analytics tier

The one-line mistake is the table's tier. Nothing fails and nothing alerts: the bill does.

1. After `send-logs.ps1`, apply the mistake:

   ```powershell
   ./scripts/set-tier.ps1 -Design Expensive
   ```

2. Show the price of it:

   ```powershell
   ./scripts/cost.ps1
   ```

   `verify.ps1` reports 1 FAIL: firewall logs are not in the data lake tier.

3. Fix it:

   ```powershell
   ./scripts/set-tier.ps1 -Design Lake
   ```

4. `verify.ps1` should report 0 FAIL.

**A table's plan can change only once a week.** Do the steps in this order and there is one plan change (step 3).
Running step 1 again afterwards needs a week's wait or a new workspace.

Events that arrived before the change stay in the analytics tier; events after it go to the lake, where analytics
rules no longer see `CommonSecurityLog`. The rule in this lab watches `FirewallAlerts_CL`, so it keeps working.

**The other mistake to say out loud:** using the daily cap to save money. When the cap is reached, collection stops
and those events are gone. `alert-t125-daily-cap` is there to tell you.
