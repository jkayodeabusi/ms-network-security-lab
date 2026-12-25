# T2·19 · AI-assisted incident response · every value the scripts use.
# Put your real values in config.local.psd1 (git-ignored): @{ Org = '...'; SubscriptionId = '...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Topic              = 'ms-security-lab-t219'
    SubscriptionId     = '<your-test-subscription-id>'   # the scripts refuse to run against any other one
    Repo               = 'velvetrow-tickets'
    Location           = 'westus2'
    DataLocation       = 'eastus'                        # a region where the Observability Agent works
    ResourceGroup      = 'rg-t219-velvetrow'
    EnableSreAgent     = $false                          # PAID per hour while it exists
}
