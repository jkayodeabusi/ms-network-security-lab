# T2·03 · Replacing Personal Access Tokens with GitHub Apps and Workload Identity Federation · every value the scripts use.
# Put your real values in config.local.psd1 (git-ignored): @{ Org = '...'; AppClientId = 'Iv23...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Topic              = 'ms-security-lab-t203'

    LedgerRepo         = 'larkfield-ledger'        # the one repo the robot needs
    NotesRepo          = 'larkfield-vault-notes'   # a private repo it must never see
    BotRepo            = 'larkfield-release-bot'   # where the workflow runs

    # From guide G4. A client ID is an identifier, not a secret.
    AppSlug            = 'larkfield-release-bot'
    AppClientId        = ''
}
