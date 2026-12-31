# T1·14 · every value the lab uses. Real tenant values go in config.local.psd1 (git-ignored).
# RUN IN A TEST SUBSCRIPTION. AKS nodes, ACR Premium and a private endpoint bill by the hour: tear down the same day.
@{
    TenantId       = 'YOUR-TENANT-ID'
    SubscriptionId = 'YOUR-SUBSCRIPTION-ID'
    AllowedCallerCidr = 'YOUR-PUBLIC-IP/32'      # who may call the webhook and the Logic App
    ResourceGroup  = 'rg-t114-quillfern'
    Location       = 'swedencentral'
    NodeVmSize     = 'Standard_D2s_v6'
    AdminGroupName = 'T1-14 AKS admins'
    AppName        = 'T1-14 Webhook sign-in'
    EnableServerless = $true

    # THE BREAK-IT LINE (break-it.md): change 'Deny' to 'Disabled' and run deploy.ps1 again.
    PolicyEffect   = 'Deny'

    # Paid: Defender for Containers is billed per node vCore. OFF unless you turn it on.
    EnableDefenderForContainers = $false
}
