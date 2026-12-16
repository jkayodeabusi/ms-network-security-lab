// Example values for deploying the Bicep on its own. deploy.ps1 normally passes these from scripts/config.psd1.
using 'main.bicep'

param pilotUserUpns = [
  't101.claims1@YOUR-DEV-TENANT.onmicrosoft.com'
  't101.claims2@YOUR-DEV-TENANT.onmicrosoft.com'
]

param breakGlassUpns = [
  'YOUR-BREAKGLASS-ACCOUNT@YOUR-DEV-TENANT.onmicrosoft.com'
]
