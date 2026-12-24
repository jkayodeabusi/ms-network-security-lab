# T2·08 · Zero-Downtime Azure App Deployments with Slots, Feature Flags and Release Gates · every value the scripts use.
# Put your real values in config.local.psd1 (git-ignored): @{ Org = '...'; SubscriptionId = '...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Topic              = 'ms-security-lab-t208'
    SubscriptionId     = '<your-test-subscription-id>'   # the scripts refuse to run against any other one

    Repo               = 'tiffinlane-checkout'
    ReleaseEnvironment = 'production'          # main only. No reviewer: at 40 deploys a day, the gate decides
    ContractEnvironment = 'database-contract'  # main only, and a person approves

    Location           = 'westus2'            # many subscriptions start with 0 App Service quota in busy regions: change this if deploy says 'quota'
    ResourceGroup      = 'rg-t208-tiffinlane'
    StackName          = 'stack-t208'
    PlanSku            = 'P0v3'                # S1 has slots too, but its one slow core sat at 100% and never started two (facts L3). Billed per hour until teardown
}
