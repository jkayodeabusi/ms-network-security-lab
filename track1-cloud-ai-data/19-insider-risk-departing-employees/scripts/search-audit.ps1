<#
.SYNOPSIS
    T1·19 · Step 6 · What did this person take? Reads the audit log and counts it per day.
.DESCRIPTION
    Read-only. Needs the View-Only Audit Logs or Audit Logs role. New events can take a while to show up.
.EXAMPLE
    .\search-audit.ps1 -Alias t119.chemist -Days 14
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [string] $Alias, [ValidateRange(1, 180)] [int] $Days = 14)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (@($cfg.Leavers.Alias) -notcontains $Alias) { throw "$Alias isn't one of this lab's leavers." }
Connect-LabCompliance -Config $cfg
$ops = 'FileDownloaded', 'FileSyncDownloadedFull', 'AnonymousLinkCreated', 'SharingInvitationCreated', 'FileUploadedToCloud', 'FileCopiedToRemovableMedia'
$q = @{ StartDate = [DateTime]::UtcNow.AddDays(-$Days); EndDate = [DateTime]::UtcNow; UserIds = "$Alias@$($cfg.UpnSuffix)"; Operations = $ops
        SessionId = "t119-$([guid]::NewGuid())"; SessionCommand = 'ReturnLargeSet'; ResultSize = 5000 }
$all = @(); $warn = @()
do { $page = @(Search-LabUnifiedAuditLog @q -WarningVariable +warn); $all += $page } while ($page.Count)
# A refused search only warns and returns nothing. Never let that read as "this person took nothing".
if (@($warn | Where-Object { "$_" -match 'Failed to process request' }).Count) { throw "The audit search failed, so this is NOT a zero: $($warn[0])" }
$all = @($all | Sort-Object Identity -Unique)      # ReturnLargeSet is unsorted and can repeat rows
Write-Step 6 "$Alias, last $Days days: $($all.Count) events"
$all | Group-Object { ([datetime]$_.CreationDate).ToString('yyyy-MM-dd') }, Operations | Sort-Object Name | Format-Table Count, Name -AutoSize | Out-Host
$all | Select-Object CreationDate, Operations, UserIds, AuditData | Export-Csv -Path (Join-Path $script:StateDir "audit-$Alias.csv") -NoTypeInformation -Encoding UTF8
