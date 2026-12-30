# T1·13 · edit this one file. Put your real SubscriptionId in config.local.psd1 (git-ignored).
@{
    SubscriptionId = 'YOUR-SUBSCRIPTION-ID'
    Location       = 'swedencentral'     # must support Bastion Developer
    VmSize         = 'Standard_D2als_v6'
    WorkRg         = 'rg-t113-work'
    GuardRg        = 'rg-t113-guard'
    AdminUsername  = 'labadmin'
    # PAID. $true turns on Defender for Servers Plan 2 for the WHOLE subscription (a 30-day trial
    # if it is unused) and creates the just-in-time policy. Teardown puts the old plan back.
    EnableJit      = $false
    AttackerName   = 't113-backup-admin' # the "stolen backup admin" for the break-it
}
