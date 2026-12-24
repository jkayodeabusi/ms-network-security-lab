// For reading and for `bicep build-params`. deploy.ps1 passes the real values.
using 'main.bicep'

param location = 'westus2'
param resourceGroupName = 'rg-t208-tiffinlane'
param releaseSubject = 'repo:<org>@<org-id>/tiffinlane-checkout@<repo-id>:environment:production'
param contractSubject = 'repo:<org>@<org-id>/tiffinlane-checkout@<repo-id>:environment:database-contract'
param operatorObjectId = '00000000-0000-0000-0000-000000000000'
