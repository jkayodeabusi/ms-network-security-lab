# T1·13 click-through (Azure portal)

**No portal screenshots yet:** none were captured in the 2026-12-30 live run, and the menu names are not checked live.
The images at the end are real script output from that run. Code lines are tagged with the same step numbers.

1. **No public address.** Search *Virtual networks* → create `vnet-t113` with subnet `snet-servers`, a network
   security group with only its default rules, and a NAT gateway for outbound. → `bicep/modules/network.bicep`
2. **Bastion Developer.** Open the VM → *Connect* → *Bastion* → sign in. Free, one session, not for production.
3. **The server.** Search *Virtual machines* → create → Security type *Trusted launch*, secure boot, vTPM and
   integrity monitoring on; *Disks* → *Encryption at host*; *Networking* → public IP *None*. Then *Policy* →
   *Machine Configuration* to see the Windows baseline result. → `bicep/modules/vm.bicep`
4. **Backups.** Search *Recovery Services vaults* → create → *Properties*: immutability *Enabled* (not locked),
   soft delete 14 days → *Backup* → the VM, Enhanced policy → *Back up now*. → `bicep/modules/vault.bicep`
5. **Second key.** Search *Resource Guards* → create it in its own resource group → vault → *Properties* →
   *Multi-User Authorization* → pick the guard. → `scripts/deploy.ps1` (Step 5)
6. **Just-in-time (paid).** *Microsoft Defender for Cloud* → *Environment settings* → Servers Plan 2 → the VM →
   *Connect* → *Request access*. → `bicep/modules/jit.bicep`, `scripts/request-access.ps1`

## The live run (2026-12-30, script output)

![Healthy lab](img/t1-13-verify-healthy.png)
*Healthy lab.*

![Attack with multi-user authorization on: refused](img/t1-13-attack-mua-on.png)
*Attack with multi-user authorization on: refused.*

![The one change](img/t1-13-mua-off.png)
*The one change.*

![Same attack with it off: allowed](img/t1-13-attack-mua-off.png)
*Same attack with it off: allowed.*

![Verify after the attack](img/t1-13-verify-after-attack.png)
*Verify after the attack.*

![Verify after restore](img/t1-13-verify-restored.png)
*Verify after restore.*
