# T1·17 · Classifying Sensitive Data with Microsoft Purview Sensitivity Labels · every value the lab uses lives here.
# RUN IN A DEV OR TRIAL TENANT. The scripts only change objects whose name starts with the prefix, plus one group setting
# (label support for groups) that teardown.ps1 puts back.
@{
    Prefix        = 'T1-17'
    TenantId      = 'YOUR-TENANT-ID'
    UpnSuffix     = 'YOUR-TENANT.onmicrosoft.com'
    OperatorUpn   = 'YOUR-ADMIN-UPN'
    UsageLocation = 'GB'

    # ── The people. The contractor is a member of the trial site. That's the mistake the label has to survive.
    ClinicalUser   = @{ Alias = 't117.clinical';   DisplayName = 'T1-17 Clinical Scientist' }
    ContractorUser = @{ Alias = 't117.contractor'; DisplayName = 'T1-17 Contractor' }

    # ── Step 4 · The label for trial results
    #   Encrypt    only the named groups can open it, each with their own rights (this lab)
    #   MarkOnly   header and watermark, no lock
    # THE BREAK-IT LINE (break-it.md): change 'Encrypt' to 'MarkOnly'.
    TrialLabelProtection = 'Encrypt'
    ClinicalRights   = 'VIEW,VIEWRIGHTSDATA,DOCEDIT,EDIT,PRINT,EXTRACT,REPLY,REPLYALL,FORWARD,OBJMODEL'
    ContractorRights = 'VIEW,VIEWRIGHTSDATA'      # no EXTRACT: they can read it, Copilot can't summarise it for them

    # ── Step 6 · What the auto-labelling policy looks for. ExactPatient needs the list uploaded (Step 2).
    AutoLabelOn = @('ExactPatient', 'ConsentForm')
}
