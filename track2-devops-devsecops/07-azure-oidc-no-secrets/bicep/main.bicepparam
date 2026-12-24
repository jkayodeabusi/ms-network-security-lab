// Shows the shape only. deploy.ps1 passes the real values, so nothing about your org or subscription lands in this file.
using 'main.bicep'

param location = 'eastus2'
param resourceGroupName = 'rg-t207-fernmoor'
param githubSubject = 'repo:<org>@<org-id>/fernmoor-claims-assistant@<repo-id>:environment:production'
param aiEndpoint = 'https://claims-assistant.invalid/'
param canary = 'CANARY-NOT-A-SECRET'
