<# What the firewall logs cost a month, both ways, from the list prices in config.psd1.
   An estimate for a made-up volume, not a bill. #>
[CmdletBinding()]
param()
. "$PSScriptRoot\common.ps1"
"Firewall logs: $($Config.FirewallGbPerDay) GB a day, kept $($Config.RetentionDays) days (USD a month, once full)"
'Analytics', 'Lake' | ForEach-Object {
    Get-MonthlyCost -Tier $_ -GbPerDay $Config.FirewallGbPerDay -RetentionDays $Config.RetentionDays -Price $Config.Price
} | Format-Table -AutoSize
