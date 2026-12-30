# Break it: the scanner is off, then someone "unsticks" the queue

Needs `EnableDefenderStorage = $true` and the EICAR test string (harmless; ask before using it). **Run live 2026-12-30** (`evidence/live-breakit-1.txt`, `-2.txt`).

1. **Baseline.** `upload.ps1 -UseEicar`, wait for the tags, `promote.ps1`: the mug is PROMOTED, the lamp is HELD.
2. **Turn scanning off:** setting the flag to `$false` isn't enough, because a redeploy only skips the resource.
   Turn it off on the account:
   `./scripts/set-scanning.ps1 -State Off`, then wait a few minutes.
3. `upload.ps1 -UseEicar`, then `promote.ps1`: **both files are HELD** (no verdict). The gate fails closed.
4. **The mistake.** Sellers complain that uploads are stuck. One line in `config.local.psd1`:

   ```diff
   - RequireCleanScan = $true
   + RequireCleanScan = $false
   ```

5. `promote.ps1`: the never-scanned test file is now in `ai-ingest`. `verify.ps1` shows 2 FAIL: step 2 (the gate) and step 5 (scanning).
6. **Restore:** remove the line, `set-scanning.ps1 -State On`, delete the test files from `ai-ingest` and `uploads`,
   run `verify.ps1` to 0 FAIL.

**Lesson:** "not marked malicious" and "passed the scan" are different rules. The same gap opens when the monthly scan
cap is reached: later files are never scanned.
