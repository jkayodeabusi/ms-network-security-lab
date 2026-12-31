@{
    Company          = 'Ravensworth Freight (made up)'
    TopGroup         = 't111-ravensworth'
    ZonesGroup       = 't111-landingzones'
    CorpGroup        = 't111-corp'
    ResourceGroup    = 'rg-t111-landing'
    Location         = 'swedencentral'
    AllowedLocations = @('swedencentral', 'westeurope')
    BlockedLocation  = 'eastus'
    # The trailing slash keeps the match to this one model
    ApprovedModels   = @('azureml://registries/azure-openai/models/gpt-4.1-mini/')
    ApprovedModel    = 'gpt-4.1-mini'
    BlockedModel     = 'gpt-5.4-mini'
    # The deployment types this subscription has quota for
    ApprovedSku      = 'Standard'
    BlockedSku       = 'DataZoneStandard'
    ExemptionDays    = 14
}
