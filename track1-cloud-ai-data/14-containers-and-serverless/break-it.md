# T1·14 · Break it: the admission control is switched off

**One line**, in `scripts/config.local.psd1` (or `config.psd1`):

```diff
- PolicyEffect = 'Deny'
+ PolicyEffect = 'Disabled'
```

1. `.\scripts\deploy.ps1 -SkipImages`
2. Wait. Azure Policy can take 15 to 30 minutes to reach the cluster.
3. `.\scripts\attack.ps1 -Run` : the privileged pod is **admitted** and lists the node's `/etc/kubernetes`.
4. `.\scripts\verify.ps1` : 5 FAIL (three policy settings, two cluster tests).
5. Put `'Deny'` back, deploy again, wait, and verify returns to 0 FAIL.

Defender still **saw** it (alerts "Privileged container detected" and "sensitive volume mount"), but seeing is not stopping.

The pod only sleeps, and the script deletes it. Do this on the lab cluster only.
The network policy is not part of the break: the probe stays blocked, which is the point of a second layer.
