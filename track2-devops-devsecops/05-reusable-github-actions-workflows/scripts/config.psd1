# T2·05 · Building Reusable GitHub Actions Workflows for 200 Repositories · every value the scripts use lives here.
# Put your real test-org name in config.local.psd1 (git-ignored). Never point this lab at your main organization.
@{
    # The GitHub organization the lab creates repos in. Must be a TEST org you own.
    Org                 = '<your-test-org>'

    # Safety latch: deploy/teardown refuse to run unless the org name contains this text,
    # or you pass -IUnderstandThisIsNotATestOrg. Set it to $null to disable the latch.
    TestOrgMustContain  = 'test'

    # public = free Actions minutes, nothing private to configure. private = also exercises Step 2's access setting.
    Visibility          = 'public'

    PlatformRepo        = 'platform-workflows'
    DotGithubRepo       = '.github'
    ServiceRepos        = @('orders-api', 'payments-api')
    DriftRepos          = @('legacy-cart')        # a pasted copy, kept so the drift report finds something
    Topic               = 'ms-security-lab-t205'  # every repo this lab creates carries it; teardown deletes only these
    ReleaseTag          = 'v1'

    # Runner labels the drift report treats as a problem (Step 1). Source: actions/runner-images README and
    # changelog, checked 2026-12-16. Update these when GitHub retires or deprecates an image.
    RetiredLabels       = @('ubuntu-20.04', 'ubuntu-18.04', 'windows-2019', 'macos-13', 'macos-14', 'macos-14-large', 'macos-14-xlarge')
    DeprecatedLabels    = @('ubuntu-22.04', 'ubuntu-22.04-arm')     # retires 2027-04-17
    FloatingLabels      = @('ubuntu-latest', 'windows-latest', 'macos-latest')

    # How long verify.ps1 waits for workflow runs to finish.
    RunTimeoutSeconds   = 900
}
