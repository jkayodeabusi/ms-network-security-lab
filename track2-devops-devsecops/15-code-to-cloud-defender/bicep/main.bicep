// T2·15 Step 1 · a registry, two running apps, and one build identity per app. No password anywhere.
targetScope = 'subscription'
param location string = 'eastus2'
param resourceGroupName string = 'rg-t215-quillon'
@description('The subject GitHub sends for main, per repo. deploy.ps1 asks GitHub for it.')
param watchSubject string
param subtitlesSubject string
@description('What runs today. Empty = a Microsoft sample page, until the first build has run.')
param watchImage string = ''
param subtitlesImage string = ''

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupName
  location: location
  tags: { lab: 'ms-security-lab-t215', safeToDelete: 'yes' }
}
module platform 'modules/platform.bicep' = {
  scope: rg
  params: { location: location }
}
module watch 'modules/app.bicep' = {
  scope: rg
  params: {
    location: location
    name: 'quillon-watch'
    onTheInternet: true // <- the only real difference between the two apps
    holds: 'viewer-data'
    image: watchImage
    buildSubject: watchSubject
    registryName: platform.outputs.registryName
    environmentId: platform.outputs.environmentId
    pullIdentityName: platform.outputs.pullIdentityName
  }
}
module subtitles 'modules/app.bicep' = {
  scope: rg
  params: {
    location: location
    name: 'quillon-subtitles'
    onTheInternet: false
    holds: 'nothing'
    image: subtitlesImage
    buildSubject: subtitlesSubject
    registryName: platform.outputs.registryName
    environmentId: platform.outputs.environmentId
    pullIdentityName: platform.outputs.pullIdentityName
  }
}
output registryName string = platform.outputs.registryName
output tenantId string = tenant().tenantId
output watchClientId string = watch.outputs.buildClientId
output subtitlesClientId string = subtitles.outputs.buildClientId
