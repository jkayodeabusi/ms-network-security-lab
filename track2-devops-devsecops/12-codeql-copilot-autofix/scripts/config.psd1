# T2·12 · Finding Code Vulnerabilities with GitHub CodeQL and Copilot Autofix · every value the scripts use.
# Put your real org name in config.local.psd1 (git-ignored): @{ Org = '...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Topic              = 'ms-security-lab-t212'
    Repo               = 'ellery-portal'
    ScanWaitMinutes    = 20
    AutofixWaitMinutes = 5
}
