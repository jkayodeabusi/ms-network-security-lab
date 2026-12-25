// For reading and for `bicep build-params`. deploy.ps1 passes the real values.
using 'main.bicep'

param location = 'westus2'
param dataLocation = 'eastus'
param resourceGroupName = 'rg-t219-velvetrow'
param deploySubject = 'repo:<org>@<org-id>/velvetrow-tickets@<repo-id>:environment:production'
param responderSubject = 'repo:<org>@<org-id>/velvetrow-tickets@<repo-id>:environment:responder'
