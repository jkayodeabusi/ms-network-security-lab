@{
    ResourceGroup        = 'rg-t112-datastores'
    Location             = 'eastus2'
    SqlLocation          = 'centralus'   # East US 2 refused new SQL servers on 2026-12-30
    # Paid. Off by default.
    EnableDefenderStorage  = $false
    EnableDefenderSql      = $false
    EnableDefenderKeyVault = $false   # subscription-wide plan, not per vault
    MalwareCapGb           = 1
    # The gate. $true = only files the scanner passed move to ai-ingest.
    RequireCleanScan       = $true
    ScanResultTag          = 'Malware Scanning scan result'   # confirm the casing on the first live run
}
