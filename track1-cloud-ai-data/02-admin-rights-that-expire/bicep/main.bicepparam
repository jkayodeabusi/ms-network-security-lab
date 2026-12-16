// Example values only. deploy.ps1 writes the real parameters to state/bicep.parameters.json for you.
using 'main.bicep'

param prefix = 'T1-02'
param approverUpns = [
  't102.approver1@YOUR-TENANT.onmicrosoft.com'
  't102.approver2@YOUR-TENANT.onmicrosoft.com'
]
param breakGlassObjectIds = [
  '00000000-0000-0000-0000-000000000000'
]
param contractorObjectId = '00000000-0000-0000-0000-000000000000'
param alertEmail = ''
