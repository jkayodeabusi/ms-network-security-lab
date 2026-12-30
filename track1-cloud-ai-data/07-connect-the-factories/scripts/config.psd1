# T1·07 · Connecting Factories to Azure · every value the lab uses lives here.
# Real tenant values go in config.local.psd1 (git-ignored). Any key there overrides this file.
@{
    Prefix         = 'T1-07'
    SubscriptionId = 'YOUR-SUBSCRIPTION-ID'     # a test subscription
    ResourceGroup  = 'rg-t107-aldergate'
    Location       = 'swedencentral'

    # THE BREAK-IT LINE (break-it.md): change $true to $false. One tunnel, no BGP.
    Resilient = $true

    # ── Step 6 · Entra Private Access. Needs a Private Access or Entra Suite licence (plus Entra ID P1), so it's OFF.
    EnablePrivateAccess = $false
    TenantId            = 'YOUR-TENANT-ID'      # only used by private-access.ps1
    EngineersGroup      = 'T1-07 Plant engineers'
}
