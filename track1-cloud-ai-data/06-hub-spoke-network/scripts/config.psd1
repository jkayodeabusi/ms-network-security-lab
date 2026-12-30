# T1·06 · Building a Secure Azure Hub-and-Spoke Network with Virtual Network Manager and Azure Firewall · every value the lab uses.
# COST: the Enable* items bill by the hour. Turn them on for a live run, and tear down the same day.
@{
    Prefix         = 't106'
    SubscriptionId = 'YOUR-SUBSCRIPTION-ID'     # a test subscription; put the real one in config.local.psd1
    ResourceGroup  = 'rg-t106-brackmoor'
    Location       = 'eastus2'
    VmSize         = 'Standard_B2ats_v2'
    OnPremRange    = '10.0.0.0/16'              # the data centre; Azure uses 10.60.0.0/16 so they never overlap

    EnableFirewall = $false     # Azure Firewall Basic
    EnableNat      = $false     # NAT Gateway on the firewall subnet (needs the firewall)
    EnableResolver = $false     # DNS Private Resolver, inbound endpoint
    EnableVms      = $false     # two small test VMs, no public IP
    EnableFlowLogs = $false     # storage account + VNet flow log
    UseHubGateway  = $false     # only if a VPN or ExpressRoute gateway already exists in the hub

    # THE BREAK-IT LINE (break-it.md): 'Deny' -> 'Allow' hands SSH and RDP back to the team's NSG.
    AdminPortAccess = 'Deny'
}
