@{
    ResourceGroup   = 'rg-t125-fernleigh'
    Location        = 'eastus2'
    Workspace       = 'law-t125-fernleigh'
    VmSize          = 'Standard_F1als_v7'
    DailyCapGb      = 1
    EnableWindowsVm = $false          # a second VM, billed by the hour
    RetentionDays   = 730             # the hospital's two-year rule
    # A made-up hospital's firewall volume, used only by cost.ps1.
    FirewallGbPerDay = 50
    # List prices, USD, East US 2, pay-as-you-go. Read from prices.azure.com on 2026-12-30.
    Price = @{
        AnalyticsPerGb          = 4.76    # Sentinel pay-as-you-go analysis
        AnalyticsRetentionGbMo  = 0.12    # after the free 90 days
        LakeIngestPerGb         = 0.05
        LakeProcessPerGb        = 0.10
        LakeStorageGbMo         = 0.023   # billed on size after 6:1 compression
    }
}
