# T1-15 settings. Put your own SubscriptionId in config.local.psd1 (git-ignored). Any key there overrides this file.
@{
    SubscriptionId       = 'YOUR-SUBSCRIPTION-ID'
    ResourceGroup        = 'rg-t115-ai-app'
    Location             = 'eastus2'
    PublisherEmail       = 'ai-lab@example.com'   # shown on API Management; use a role mailbox
    ModelName            = 'gpt-5.4-mini'
    ModelSku             = 'DataZoneStandard'
    ModelVersion         = '2026-03-17'
    ModelCapacity        = 20                      # thousands of tokens per minute
    TokensPerMinute      = 4000                    # the gateway budget for each customer

    # The switches the story flips. These are the safe values.
    AllowLocalAuth       = $false                  # break-it: $true, then deploy again
    EnableGuardrail      = $true
    EnableGatewayControls = $true
    ScopeBillingToCaller = $true

    EnableDefenderAi     = $false                  # Step 7. Paid plan on the WHOLE subscription (30-day trial if never used)
}
