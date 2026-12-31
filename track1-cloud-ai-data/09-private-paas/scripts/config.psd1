# T1·09 · every value the lab uses lives here. Put your real ones in config.local.psd1 (git-ignored).
# The records are made up. Never put real health data in this lab.
@{
    SubscriptionId = 'YOUR-SUBSCRIPTION-ID'     # a test subscription
    ResourceGroup  = 'rg-t109-oakvane'
    Location       = 'swedencentral'
    VmSize         = 'Standard_F1als_v7'

    # Step 7 · AI beat. Azure AI Search Basic is billed by the hour (about $0.10), so it's OFF.
    EnableSearch   = $false
    OperatorIp     = ''                          # your public IP; needed only when EnableSearch is on

    # Step 8 · DNS Private Resolver for on-premises name resolution: $180 a month, billed by the hour, so it's OFF.
    EnableResolver = $false
}
