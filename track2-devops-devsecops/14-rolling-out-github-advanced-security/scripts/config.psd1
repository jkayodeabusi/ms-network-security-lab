# T2·14 · Rolling Out GitHub Advanced Security Across 1,400 Repositories · every value the scripts use.
# Put your real org name in config.local.psd1 (git-ignored): @{ Org = '...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Topic              = 'ms-security-lab-t214'
    Services           = @('brackenfold-rooms', 'brackenfold-booking', 'brackenfold-loyalty', 'brackenfold-kiosk', 'brackenfold-newsletter')
    Handbook           = 'brackenfold-handbook'
    OwnScan            = @('brackenfold-kiosk')          # has its own CodeQL workflow ("advanced setup")
    Teams              = @('t214-rooms', 't214-booking', 't214-loyalty')
    SecurityTeam       = 't214-security'                 # gets the security manager role
    Class              = 'js/path-injection'             # the campaign's one class of alert
    CampaignName       = 'Stay inside the folder'
    CampaignDays       = 14
    ScanWaitMinutes    = 15
    AutofixWaitMinutes = 5
}
