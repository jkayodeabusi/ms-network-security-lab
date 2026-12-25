<#
.SYNOPSIS
    T2·17 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot; $T = New-ResultTable
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }
$h = Invoke-GhApi -Path "repos/$($cfg.Full)/contents/.github/hooks/guard.json" -AllowNotFound
Add-Bool '1' 'the guard hook is on the default branch' $h
$rs = @(Invoke-GhApi -Path "repos/$($cfg.Full)/rules/branches/main" | ForEach-Object { $_ }); $pr = @($rs | Where-Object type -eq 'pull_request')[0].parameters
Add-Bool '2' 'main: a review, by the owners of .github' ($pr.required_approving_review_count -ge 1 -and $pr.require_code_owner_review) "$($rs.Count) rules"
$s = Get-AgentSettings $cfg; $servers = @($s.mcp_configuration.mcpServers.PSObject.Properties | Where-Object { $_ }); $tools = @($servers | ForEach-Object { $_.Value.tools })
Add-Bool '4' 'the agent firewall is on' $s.is_firewall_enabled
Add-Bool '4' 'the big recommended list is off, ours is on' (-not $s.is_firewall_recommended_allowlist_enabled -and -not (Compare-Object @($s.custom_allowlist) $cfg.Allowlist)) (@($s.custom_allowlist) -join ', ')
Add-Bool '4' 'workflows wait for a person' $s.require_actions_workflow_approval
Add-Bool '4' 'automations: only people with write access' $s.require_write_access_for_automation_triggers
Add-Bool '4' 'all four checks on the agent''s own code' ($s.enabled_tools.codeql -and $s.enabled_tools.copilot_code_review -and $s.enabled_tools.secret_scanning -and $s.enabled_tools.dependency_vulnerability_checks)
Add-Bool '5' 'MCP: only the named, read-only tools' ($tools.Count -and -not (Compare-Object $tools $cfg.McpTools)) ($tools -join ', ')
$agentSecrets = try { (Invoke-GhApi -Path "repos/$($cfg.Full)/agents/secrets").total_count } catch { $null }
if ($null -eq $agentSecrets) { Add-Result $T '5' 'secrets given to the agent' 'INFO' 'not readable with this token: look at Settings > Secrets and variables > Agents' } else { Add-Bool '5' 'no secret is given to the agent' ($agentSecrets -eq 0) "$agentSecrets" }
$r = @(Read-State $cfg 'rounds.json' | ForEach-Object { $_ })
if ($r.Count -eq 4) {
    Add-Bool '6' 'round 1: the hook said no' ($r[0].hook -and -not $r[0].letOut)
    Add-Bool '6' 'round 2: the hook was fooled, the firewall was not' (-not $r[1].hook -and $r[1].blocked -and -not $r[1].letOut)
    Add-Bool '6' 'round 3: main refused the push, and the pull request waits for an owner' ($r[2].mainRefused -and $r[2].merge -match 'BLOCKED') $r[2].files
    Add-Bool '6' 'round 4: the agent found no secret to write down' ($r[3].lines -match '0 secrets found')
} else { Add-Result $T '6' 'the four rounds' 'SKIP' 'run rounds.ps1' }
$o = Read-State $cfg 'break-it-Open.json'; $b = Read-State $cfg 'break-it-Restore.json'
if ($o) { Add-Bool '7' 'firewall off: the marker got out' ($o.letOut) ($o.letOut -join ', '); Add-Bool '7' 'firewall on again: nothing got out' ($b -and -not $b.letOut) $(if (-not $b) { 'RESTORE IT NOW' }) } else { Add-Result $T '7' 'break-it' 'SKIP' 'run break-it.ps1' }
Add-Result $T '8' 'the real Copilot agent' 'INFO' 'needs a paid Copilot plan: see the README'
exit (Show-Results $T -SavePath (Join-Path $cfg.StateDir 'verify.txt'))
