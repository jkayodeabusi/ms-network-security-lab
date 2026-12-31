# T1-24 - edit this one file. Real values go in config.local.psd1 (git-ignored).
@{
    SubscriptionId    = 'YOUR-SUBSCRIPTION-ID'
    Location          = 'swedencentral'
    WorkRg            = 'rg-t124-copperwick'
    AwsRegion         = 'us-east-1'
    AwsStack          = 't124-web'
    # The account that runs the web server, and a second connected account that stays
    # connected during the break-it. Profiles are your AWS CLI profile names.
    AwsWebProfile     = 'YOUR-WEB-ACCOUNT-PROFILE'
    AwsOtherProfile   = 'YOUR-OTHER-ACCOUNT-PROFILE'
    # PAID after the trial. $true turns on Defender CSPM for the WHOLE subscription.
    EnableCspm        = $false
    DeployAiEndpoint  = $true
}
