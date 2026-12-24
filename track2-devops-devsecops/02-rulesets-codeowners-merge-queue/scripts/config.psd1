# T2·02 · Protecting GitHub Branches with Rulesets, CODEOWNERS and Merge Queue · every value the scripts use.
# Put your real test-org name in config.local.psd1 (git-ignored).
@{
    Org                 = '<your-test-org>'
    TestOrgMustContain  = 'test'
    Topic               = 'ms-security-lab-t202'
    Repo                = 'tillbridge-payments'
    Visibility          = 'public'            # rulesets and the merge queue work on public repos in a Free org
    OwnersTeam          = 't202-payments-owners'
    DevelopersTeam      = 't202-developers'

    # Applied in this order
    Rulesets            = @('main-protection.json', 'merge-queue.json', 'release-tags.json')

    EnableSignedCommits = $false              # turn on only when everyone signs: unsigned commits block the merge (facts R7)
    EnablePushRules     = $false              # needs GitHub Team or Enterprise Cloud AND a private/internal repo
    EnableOrgRuleset    = $false              # needs GitHub Team or Enterprise Cloud; 'evaluate' needs Enterprise. Touches EVERY repo.
}
