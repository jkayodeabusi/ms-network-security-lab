<# Puts both devices back on the network: deletes the two quarantine rules. #>
[CmdletBinding()]
param()
. "$PSScriptRoot\common.ps1"
foreach ($d in 'ward', 'mri') {
    foreach ($r in 'quarantine-inbound', 'quarantine-outbound') {
        Invoke-Az network nsg rule delete -g $Config.ResourceGroup --nsg-name "nsg-vm-t126-$d" -n $r
    }
}
'Released.'
