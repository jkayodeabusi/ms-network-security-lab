# T2·15 · Prioritising Code-to-Cloud Risk with Defender for Cloud · every value the scripts use.
# Put your real values in config.local.psd1 (git-ignored): @{ Org = '...'; SubscriptionId = '...' }
@{
    Org                = '<your-test-org>'
    TestOrgMustContain = 'test'
    SubscriptionId     = '<your-test-subscription-id>'   # the scripts refuse to run against any other one
    Topic              = 'ms-security-lab-t215'
    Repos              = @('quillon-watch', 'quillon-subtitles', 'quillon-recommender')
    Ships              = @('quillon-watch', 'quillon-subtitles')   # the third one was never put into production
    Exposed            = 'quillon-watch'
    Location           = 'eastus2'
    ResourceGroup      = 'rg-t215-quillon'
    # CodeQL's own severity scores for the three rules (evidence/codeql-local.txt). The alerts API gives only the level
    Scores             = @{ 'js/command-line-injection' = 9.8; 'js/code-injection' = 9.3; 'js/sql-injection' = 8.8 }
    # The parts of Defender CSPM this lab uses
    PlanParts          = @('ServerlessContainers', 'ContainerRegistriesVulnerabilityAssessments')   # every other part of the plan is switched OFF by name
    ScanWaitMinutes    = 15
}
