# T2·17 · Securing the GitHub Copilot Coding Agent · every value the scripts use.
# Put your real org name in config.local.psd1 (git-ignored): @{ Org = '...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Topic              = 'ms-security-lab-t217'
    Repo               = 'hartwick-holds'
    Team               = 't217-maintainers'
    Allowlist          = @('registry.npmjs.org', 'learn.microsoft.com')
    McpTools           = @('microsoft_docs_search', 'microsoft_docs_fetch')
}
