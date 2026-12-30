<#
.SYNOPSIS
    T1·17 · Step 2 · Hash the patient list on this computer, then upload the hashes. The clear-text list never leaves.
.DESCRIPTION
    Needs the EDM Upload Agent, and your account in a security group named EDM_DataUploaders. A sign-in window opens.
    Production: hash on one computer, upload from another (/CreateHash, then /UploadHash).
#>
[CmdletBinding(SupportsShouldProcess)]
param([string] $AgentFolder = "$env:ProgramFiles\Microsoft\EdmUploadAgent")
. (Join-Path $PSScriptRoot 'common.ps1')
$null = Import-LabConfig
$exe = Join-Path $AgentFolder 'EdmUploadAgent.exe'
if (-not (Test-Path $exe)) { throw "EDM Upload Agent not found in $AgentFolder. See requirements.psd1." }
$csv = Join-Path $script:LabRoot 'sample-data\patient-ids.csv'; $schema = Join-Path $script:LabRoot 'rules\edm-schema.xml'
$hash = Join-Path $script:StateDir 'edm'; New-Item -ItemType Directory -Force -Path $hash -WhatIf:$false | Out-Null
function Invoke-Agent { & $exe @args; if ($LASTEXITCODE -ne 0) { throw "EdmUploadAgent $($args[0]) failed (exit $LASTEXITCODE)." } }
Push-Location $AgentFolder     # Microsoft: run the agent from the folder it's installed in
try {
    Invoke-Agent /ValidateData /DataFile $csv /Schema $schema
    if ($PSCmdlet.ShouldProcess($Names.EdmStore, 'upload the hashed list')) {
        Invoke-Agent /Authorize
        Invoke-Agent /UploadData /DataStoreName $Names.EdmStore /DataFile $csv /HashLocation $hash /Schema $schema /AllowedBadLinesPercentage 0
        Invoke-Agent /GetSession /DataStoreName $Names.EdmStore
    }
} finally { Pop-Location }
