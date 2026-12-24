# T2·07 · Deploying to Azure from GitHub Actions Without Secrets Using OIDC · every value the scripts use.
# Put your real values in config.local.psd1 (git-ignored): @{ Org = '...'; SubscriptionId = '...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Topic              = 'ms-security-lab-t207'
    SubscriptionId     = '<your-test-subscription-id>'   # the scripts refuse to run against any other one

    AppRepo            = 'fernmoor-claims-assistant'     # the one repo Azure trusts
    PlaygroundRepo     = 'fernmoor-playground'           # the repo next door
    AttackBranch       = 'quick-fix'

    Environment        = 'production'
    WaitMinutes        = 1        # 5 or more at work: long enough for someone to stop it
    PreventSelfReview  = $false   # $true at work. $false here because a one-person lab couldn't approve its own runs

    Location           = 'eastus2'
    ResourceGroup      = 'rg-t207-fernmoor'
    IdentityName       = 'id-t207-deploy-prod'
    AiEndpoint         = 'https://claims-assistant.invalid/'   # placeholder: the real AI app is T1·15
}
