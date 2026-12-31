@{
    ResourceGroup = 'rg-t126-fernleigh'
    Location      = 'eastus2'
    Workspace     = 'law-t126-fernleigh'
    VmSize        = 'Standard_F1als_v7'
    TestUser      = 't126-clinician'    # made-up account, created by deploy.ps1, deleted by teardown.ps1
    Approver      = ''                  # put your own mailbox in config.local.psd1 (git-ignored)
}
