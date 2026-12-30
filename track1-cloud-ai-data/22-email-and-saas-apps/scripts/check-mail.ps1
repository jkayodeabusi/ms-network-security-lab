<#
.SYNOPSIS
    T1·22 · Where did the test mail go? Lists quarantine and the message trace for the two finance mailboxes. Changes nothing.

.DESCRIPTION
    The trace can lag by several minutes. -WaitMinutes keeps looking, and stops as soon as a mail shows up in either mailbox.
    -Subject looks only at mails with that text in the subject. -Mailbox looks at one mailbox, such as payroll.
#>
[CmdletBinding()]
param([ValidateRange(1, 48)] [int] $Hours = 4, [ValidateRange(0, 30)] [int] $WaitMinutes = 0, [string] $Subject = '', [string] $Mailbox = '')

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabMail -Config $cfg
$from = (Get-Date).ToUniversalTime().AddHours(-$Hours); $until = (Get-Date).AddMinutes($WaitMinutes)
do {
    $seen = 0; $out = @()
    foreach ($p in $cfg.Finance | Where-Object { $_.Alias -like "*$Mailbox*" }) {
        $to = (Get-Date).ToUniversalTime()
        $q = @(Get-QuarantineMessage -RecipientAddress (Get-Upn $p) -StartReceivedDate $from -EndReceivedDate $to | Where-Object { $_.Subject -like "*$Subject*" })
        $t = @(Get-MessageTraceV2 -RecipientAddress (Get-Upn $p) -StartDate $from -EndDate $to | Where-Object { $_.Subject -like "*$Subject*" })
        $seen += $q.Count + $t.Count
        $out += "`n$($p.DisplayName)"
        foreach ($m in $q) { $out += "  QUARANTINED  $($m.Subject)  (type: $($m.Type), policy type: $($m.PolicyType), policy: $($m.PolicyName))"
            # The header says which protection won, and whether the mail really carried the CFO's name.
            $h = "$((Get-QuarantineMessageHeader -Identity $m.Identity).Header)" -replace '\r?\n\s+', ' '
            $named = $h -match ('(?im)^\s*From:\s*"?' + [regex]::Escape($cfg.Cfo.DisplayName))
            $out += "               category: $([regex]::Match($h, 'CAT:\w+').Value), carried the CFO's name: $(if ($named) { 'yes' } else { 'NO, so this mail does not test the CFO policy' })"
        }
        foreach ($m in $t) { $out += "  trace: $($m.Status)  $($m.Subject)  ($($m.Received) UTC)" }
        if (-not $q -and -not $t) { $out += '  nothing yet. The trace can lag by a few minutes.' }
    }
    $again = -not $seen -and (Get-Date) -lt $until
    if ($again) { Write-Host '  nothing yet, looking again...'; Start-Sleep -Seconds 20 }
} while ($again)
$out | ForEach-Object { Write-Host $_ }
Disconnect-ExchangeOnline -Confirm:$false
