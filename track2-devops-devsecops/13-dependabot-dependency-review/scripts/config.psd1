# T2·13 · Securing Open Source Dependencies with Dependabot and Dependency Review · every value the scripts use.
# Put your real org name in config.local.psd1 (git-ignored): @{ Org = '...' }
@{
    Org                   = '<your-test-org>'
    TestOrgMustContain    = 'test'
    Topic                 = 'ms-security-lab-t213'
    Repo                  = 'larkmoor-dispatch'
    KevUrl                = 'https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json'
    ScanWaitMinutes       = 15
    AlertWaitMinutes      = 15
    DependabotWaitMinutes = 15
}
