# T2·01 · Setting Up a Secure GitHub Enterprise with Entra ID SSO and SCIM · every value the scripts use.
# Put your real test-org name in config.local.psd1 (git-ignored). Never point this lab at your main organization:
# apply-baseline.ps1 changes ORG-WIDE member privileges (teardown.ps1 puts them back from a snapshot).
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    Enterprise         = ''      # optional: your GHEC trial's enterprise slug. Empty = enterprise checks read SKIP.

    # Step 4 · the org baseline. One PATCH per setting, read back after each: a plan that lacks a setting reports it
    # instead of failing the whole run (internal repositories exist only on Enterprise).
    Baseline = @{
        default_repository_permission           = 'none'    # nobody reads a repo just by being a member
        members_can_create_public_repositories  = $false
        members_can_create_private_repositories = $false
        members_can_create_internal_repositories = $true    # inner source stays inside the enterprise
        members_can_fork_private_repositories   = $false    # the hook: a fork in a personal account
        members_can_create_public_pages         = $false
        deploy_keys_enabled_for_repositories    = $false
    }

    # Step 3 · display name of the Entra enterprise app, for entra-provisioning-status.ps1 (read-only)
    EntraAppName       = 'GitHub Enterprise Managed User (OIDC)'

    # Step 9 · who should have access: CSV with github_login, upn, account_enabled (True/False). Lives in state/ (git-ignored).
    RosterFile         = 'roster.csv'
}
