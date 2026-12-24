# T2·09 · Securing Packages and Build Provenance with Azure Artifacts and GitHub Attestations · every value the scripts use.
# Put your real values in config.local.psd1 (git-ignored): @{ Org = '...'; AdoOrg = '...'; SubscriptionId = '...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Topic              = 'ms-security-lab-t209'
    SubscriptionId     = '<your-test-subscription-id>'    # only for the managed identity, which is free
    AdoOrg             = '<your-test-azure-devops-org>'   # connected to the same Entra tenant as the subscription

    ToolsRepo          = 'orrin-build-tools'
    ToolsVersion       = 'v1.0.0'
    AppRepo            = 'orrin-pump-console'

    Feed               = 'orrin-packages'
    View               = 'Release'
    Approved           = @(@{ Name = 'semver'; Version = '7.8.6' })
    Unapproved         = @{ Name = 'left-pad'; Version = '1.3.0' }   # harmless stand-in for what an assistant invents

    Location           = 'eastus2'
    ResourceGroup      = 'rg-t209-orrin'
}
