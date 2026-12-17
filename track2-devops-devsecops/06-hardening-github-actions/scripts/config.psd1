# T2·06 · Hardening GitHub Actions Runners and Workflows Against Supply Chain Attacks · every value the scripts use.
# Put your real test-org name in config.local.psd1 (git-ignored). Never point this lab at your main organization:
# apply-org-policy.ps1 changes ORG-WIDE Actions settings (teardown.ps1 puts them back from a snapshot).
@{
    Org                 = '<your-test-org>'
    TestOrgMustContain  = 'test'
    Topic               = 'ms-security-lab-t206'   # every repo this lab creates carries it; teardown deletes only these

    ActionRepo          = 'setup-tool'              # the demo action we own (Step 10 moves its v1 tag)
    LockedRepo          = 'quillstack-sdk'          # caller onboarded to the lockfile (Step 3)
    UnlockedRepo        = 'quillstack-legacy'       # same caller, no lockfile
    VulnerableRepo      = 'quillstack-vulnerable'   # Steps 5-8, vulnerable versions
    FixedRepo           = 'quillstack-fixed'        # Steps 5-8, fixed versions (also onboarded to the lockfile)
    VulnerableVisibility = 'private'                # private: no stranger can fork or file issues against the demo
    Visibility          = 'public'                  # everything else (free minutes; environments with reviewers)
    ReleaseTag          = 'v1'

    # Step 2 · allowed actions. Your org's own actions are allowed by pattern; GitHub-owned actions by the flag.
    # The blocklist entry (prefix !) is the Aug 2025 feature (facts P8). Whether the REST API accepts it is CHECK (P9):
    # apply-org-policy.ps1 tries, reads it back, and tells you to add it in the UI if the API refused it.
    BlockPatterns       = @('!tj-actions/changed-files@*')

    # Step 4 · the Require lockfile policy targets only the lab's callers, so nothing else in the org is blocked.
    PolicyName          = 'T2-06 Require lockfile'
    PolicyRepos         = @('quillstack-sdk', 'quillstack-legacy', 'quillstack-fixed')

    # Step 6 · who needs approval before their workflows run on a fork PR (facts P11).
    ForkApprovalPolicy  = 'all_external_contributors'

    RunTimeoutSeconds   = 900
}
