<#
.SYNOPSIS
    T2·05 Step 11 · the Azure Pipelines version, for real: the shared template, one service that extends it, and three ways around it.
.DESCRIPTION
    Makes two repos, one variable group and four pipelines (free) in your TEST project. Nothing else there is touched.
    Then it runs the good pipeline and the three in azure-pipelines/bypass/, and prints what Azure DevOps did with each.
    At the end the pipelines are disabled, so the nightly schedule doesn't keep running.
    Needs: Azure CLI with the azure-devops extension, signed in; git; one free hosted pipeline job.
.EXAMPLE
    ./prove-azure-pipelines.ps1 -Organization https://dev.azure.com/<org> -Project <project> -WhatIf
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [string] $Organization, [Parameter(Mandatory)] [string] $Project, [switch] $KeepEnabled)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$root = Split-Path -Parent $PSScriptRoot; $Organization = $Organization.TrimEnd('/')
$ado = '499b84ac-1321-427f-aa17-267ca6975798'   # Azure DevOps itself, the same ID in every tenant
$stateDir = Join-Path $root 'state'; $null = New-Item -ItemType Directory -Force $stateDir -WhatIf:$false
$platform = 'platform-pipelines'; $service = 'orders-api'; $group = 'brightwell-build'; $mark = 'ms-security-lab-t205'
if (-not $PSCmdlet.ShouldProcess("$Project", "create repos $platform and $service, variable group $group with a required-template check, and four pipelines; run them")) { return }

$token = "$(Invoke-Native { & az account get-access-token --resource $ado --query accessToken -o tsv })".Trim()
if (-not $token) { throw 'Sign in first: az login' }
function Invoke-Ado([string] $Method, [string] $Path, $Body, [string] $Api = '7.1') {
    $sep = if ($Path -match '\?') { '&' } else { '?' }
    $p = @{ Method = $Method; Uri = "$Organization/$Path${sep}api-version=$Api"; Headers = @{ Authorization = "Bearer $token" } }
    if ($null -ne $Body) { $p.Body = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json $Body -Depth 12)); $p.ContentType = 'application/json' }
    try { Invoke-RestMethod @p } catch { throw "$Method $($Path -replace '\?.*'): $($_.ErrorDetails.Message)$(if (-not $_.ErrorDetails) { $_.Exception.Message })" }
}
# The sign-in for git goes through the environment: never in a file, never on a command line
$env:GIT_CONFIG_COUNT = '1'; $env:GIT_CONFIG_KEY_0 = 'http.extraheader'; $env:GIT_CONFIG_VALUE_0 = "Authorization: Bearer $token"; $env:GIT_TERMINAL_PROMPT = '0'
$me = @('-c', 'user.name=ms-security-lab', '-c', 'user.email=lab@users.noreply.github.com', '-c', 'core.autocrlf=false')
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('lab-' + [guid]::NewGuid().ToString('N').Substring(0, 8)); $null = New-Item -ItemType Directory $tmp
$proj = Invoke-Ado GET "_apis/projects/$Project"

function Publish-Repo([string] $Name, [scriptblock] $Fill, [string] $Tag) {
    $repo = (Invoke-Ado GET "$Project/_apis/git/repositories").value | Where-Object name -eq $Name
    $new = -not $repo
    if ($new) { $repo = Invoke-Ado POST "$Project/_apis/git/repositories" @{ name = $Name; project = @{ id = $proj.id } } }
    $dir = Join-Path $tmp $Name
    Invoke-Native { & git clone --quiet $repo.remoteUrl $dir } | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "git clone of $Name failed" }
    Push-Location $dir
    try {
        $empty = -not (Invoke-Native { & git ls-remote --heads origin main } | Out-String).Trim()
        if (-not $empty -and (Get-Content README.md -Raw -ErrorAction SilentlyContinue) -notmatch $mark) { throw "$Name exists and isn't this lab's repo. Nothing was changed there." }
        if ($empty) { Invoke-Native { & git checkout --quiet -B main } | Out-Null }
        & $Fill
        "# $Name`n`nLab repo ($mark). Safe to delete.`n" | Set-Content README.md -Encoding UTF8
        Invoke-Native { & git add -A; & git @me commit --quiet -m 'T2-05 step 11' } | Out-Null
        Invoke-Native { & git push --quiet -u origin main } | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "push to $Name failed" }
        if ($Tag -and -not (Invoke-Native { & git ls-remote --tags origin $Tag } | Out-String).Trim()) { Invoke-Native { & git tag $Tag; & git push --quiet origin $Tag } | Out-Null }
        Write-Ok "repo $Name$(if ($Tag) { ", tag $Tag" })"
    } finally { Pop-Location }
    return $repo
}
$R = [ordered]@{ ran = (Get-Date).ToString('o') }
try {
    Write-Step '11a' 'Two repos: the shared template, and one service that extends it'
    $pRepo = Publish-Repo $platform { Copy-Item (Join-Path $root 'azure-pipelines\templates') . -Recurse -Force } 'v1' | Select-Object -Last 1
    $sRepo = Publish-Repo $service {
        Copy-Item (Join-Path $root "service-repos\$service\*") . -Recurse -Force
        if (Test-Path .github) { Remove-Item .github -Recurse -Force }   # GitHub's version of the same pipeline
        Copy-Item (Join-Path $root 'azure-pipelines\azure-pipelines.yml') . -Force; Copy-Item (Join-Path $root 'azure-pipelines\bypass') . -Recurse -Force } | Select-Object -Last 1

    Write-Step '11b' 'The shared values, and the check that protects them'
    $g = (Invoke-Ado GET "$Project/_apis/distributedtask/variablegroups?groupName=$group").value | Select-Object -First 1
    if (-not $g) {
        $g = Invoke-Ado POST '_apis/distributedtask/variablegroups' @{ type = 'Vsts'; name = $group; description = $mark; variables = @{ TEAM = @{ value = 'platform' } }
            variableGroupProjectReferences = @(@{ name = $group; description = $mark; projectReference = @{ id = $proj.id; name = $proj.name } }) }
    }
    Write-Ok "variable group $group"
    # The repo name must be written as in the pipeline: only the name in the same project, <project>/<name> in another one.
    # With "<project>/<name>" for a repo in the same project, the check refused every pipeline, the good one too.
    $rule = @{ extendsChecks = @(@{ repositoryType = 'git'; repositoryName = $platform; repositoryRef = 'refs/tags/v1'; templatePath = 'templates/build-service.yml' }) }
    $have = (Invoke-Ado GET "$Project/_apis/pipelines/checks/configurations?resourceType=variablegroup&resourceId=$($g.id)&`$expand=settings" -Api '7.1-preview.1').value | Where-Object { $_.type.name -eq 'ExtendsCheck' }
    if ($have -and $have.settings.extendsChecks[0].repositoryName -ne $platform) { throw "the check on $group points to another repo. Look at it first: Pipelines > Library > $group > Approvals and checks." }
    if (-not $have) {
        $null = Invoke-Ado POST "$Project/_apis/pipelines/checks/configurations" -Api '7.1-preview.1' -Body @{
            type = @{ id = '4020E66E-B0F3-47E1-BC88-48F3CC59B5F3'; name = 'ExtendsCheck' }   # "Required template" in the portal
            resource = @{ type = 'variablegroup'; id = "$($g.id)"; name = $group }
            settings = $rule }
    }
    Write-Ok "required template on ${group}: $platform, refs/tags/v1, templates/build-service.yml"

    Write-Step '11c' 'Four pipelines: the good one, and three ways around the template'
    $todo = @(@("$service", 'azure-pipelines.yml', 'succeeded'), @("$service-1-no-template", 'bypass/1-no-template.yml', 'failed'),
        @("$service-2-wrong-ref", 'bypass/2-wrong-ref.yml', 'failed'), @("$service-3-tests-off", 'bypass/3-tests-off.yml', 'succeeded'))
    $all = (Invoke-Ado GET "$Project/_apis/pipelines").value; $ids = @()
    foreach ($t in $todo) {
        $p = $all | Where-Object name -eq $t[0]
        if (-not $p) { $p = Invoke-Ado POST "$Project/_apis/pipelines" @{ name = $t[0]; folder = '\'; configuration = @{ type = 'yaml'; path = $t[1]; repository = @{ id = $sRepo.id; type = 'azureReposGit' } } } }
        $d = Invoke-Ado GET "$Project/_apis/build/definitions/$($p.id)"; if ($d.queueStatus -ne 'enabled') { $d.queueStatus = 'enabled'; $null = Invoke-Ado PUT "$Project/_apis/build/definitions/$($p.id)" $d }
        $ids += $p.id
    }
    # Every pipeline gets permission, the bad ones too: as if somebody had clicked "Permit". So only the check is left to stop them.
    $permit = @{ pipelines = @($ids | ForEach-Object { @{ id = $_; authorized = $true } }) }
    $null = Invoke-Ado PATCH "$Project/_apis/pipelines/pipelinepermissions/variablegroup/$($g.id)" $permit '7.1-preview.1'
    $null = Invoke-Ado PATCH "$Project/_apis/pipelines/pipelinepermissions/repository/$($proj.id).$($pRepo.id)" $permit '7.1-preview.1'
    Write-Ok 'all four are permitted to use the values and the template repo'

    Write-Step '11d' 'Run all four'
    $runs = for ($i = 0; $i -lt $todo.Count; $i++) { $b = Invoke-Ado POST "$Project/_apis/pipelines/$($ids[$i])/runs" @{ resources = @{ repositories = @{ self = @{ refName = 'refs/heads/main' } } } }; [pscustomobject]@{ name = $todo[$i][0]; want = $todo[$i][2]; id = $b.id } }
    $end = (Get-Date).AddMinutes(12)
    do { Start-Sleep -Seconds 10; $now = foreach ($x in $runs) { Invoke-Ado GET "$Project/_apis/build/builds/$($x.id)" } } while (($now | Where-Object status -ne 'completed') -and (Get-Date) -lt $end)
    $bad = @()
    foreach ($x in $runs) {
        $b = $now | Where-Object id -eq $x.id; $tl = (Invoke-Ado GET "$Project/_apis/build/builds/$($x.id)/timeline").records
        $said = @($tl | Where-Object type -eq 'Checkpoint' | ForEach-Object { (Invoke-Ado GET "$Project/_apis/pipelines/checks/runs/$($_.id)?`$expand=1" -Api '7.1-preview.1').checkRuns } | ForEach-Object { "check $($_.status): $($_.resultMessage)" })
        $why = $said + @($b.validationResults.message) + @($tl.issues.message) | Where-Object { $_ } | Select-Object -Unique -First 2
        $jobs = @($tl | Where-Object type -eq 'Job' | Sort-Object order | ForEach-Object { "$($_.name): $($_.result)" })
        $R[$x.name] = [ordered]@{ run = $x.id; status = $b.status; result = $b.result; jobs = $jobs; why = $why }
        Write-Host ('  {0,-28} {1}' -f $x.name, $(if ($b.status -eq 'completed') { $b.result } else { $b.status })) -ForegroundColor $(if ($b.result -eq $x.want) { 'Green' } else { 'Red' })
        $jobs | ForEach-Object { Write-Note "    $_" }; $why | ForEach-Object { Write-Note "    $_" }
        if ($b.result -ne $x.want) { $bad += $x.name }
    }
    if (-not $KeepEnabled) {
        foreach ($id in $ids) { $d = Invoke-Ado GET "$Project/_apis/build/definitions/$id"; $d.queueStatus = 'disabled'; $null = Invoke-Ado PUT "$Project/_apis/build/definitions/$id" $d }
        Write-Ok 'all four pipelines are disabled again (no nightly runs)'
    }
} finally {
    'GIT_CONFIG_COUNT', 'GIT_CONFIG_KEY_0', 'GIT_CONFIG_VALUE_0', 'GIT_TERMINAL_PROMPT' | ForEach-Object { Remove-Item "Env:$_" -ErrorAction SilentlyContinue }
    for ($i = 1; (Test-Path $tmp) -and $i -le 5; $i++) { Start-Sleep -Seconds 1; Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    $R | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $stateDir 'azure-pipelines.json') -Encoding UTF8
}
if ($bad) { throw "Not as expected: $($bad -join ', ')" }
Write-Host ''; Write-Ok 'the template can be required. Way 3 went through, because the template itself offers that switch'
