# T2·11 · Stopping Leaked Secrets with GitHub Secret Scanning and Push Protection · every value the scripts use.
# Put your real org name in config.local.psd1 (git-ignored): @{ Org = '...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Topic              = 'ms-security-lab-t211'
    Repo               = 'marigold-payouts'
    AlertWaitMinutes   = 10

    # Step 7 only: needs GitHub Secret Protection, a paid product on the Team or Enterprise plan. Nothing here is used by the free steps.
    ReviewersTeam      = 'secret-reviewers'
}
