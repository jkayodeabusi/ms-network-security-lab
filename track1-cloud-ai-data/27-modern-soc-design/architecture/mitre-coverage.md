# Detection coverage of the rules built so far

Read from the Bicep on 31 December 2026. **The Sentinel MITRE ATT&CK page was not opened**: both labs are torn down.

| Detection | Type | Tagged | What the query really tests | Honest mapping |
|---|---|---|---|---|
| T1·25 "High-severity firewall event" ([code](../../25-cost-effective-siem/bicep/modules/detection.bicep)) | Sentinel scheduled rule | Exfiltration, no technique | Any firewall event of severity 7 or higher in the copied table | None yet. A severity number doesn't show data leaving. |
| T1·26 "Intrusion signal" ([code](../../26-automated-response/bicep/modules/siem.bicep)) | Sentinel scheduled rule | Impact, no technique | A sign-in from abroad **or** a mass file rename (made-up rows) | Split in two: T1078 Valid Accounts and T1486 Data Encrypted for Impact |
| T1·02 "Break-glass account signed in" ([code](../../02-admin-rights-that-expire/bicep/main.bicep)) | Azure Monitor log alert | None | Any sign-in by an emergency access account | It isn't a Sentinel rule, so the MITRE page doesn't count it |

**Result:** two of Sentinel's 14 Enterprise tactics claimed, no techniques.

## Before claiming a square

1. Split the T1·26 rule and add the technique to each half.
2. Remove the Exfiltration tag from the T1·25 rule until the query tests for it.
3. Send a test signal for each rule and record that it fired once.
4. List detections the page doesn't show: custom detections, Azure Monitor alerts and product detections.
5. Review ICS and Mobile separately.
