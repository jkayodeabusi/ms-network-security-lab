# T1·18 · Preventing Data Leaks with Microsoft Purview DLP · every value the lab uses lives here.
# RUN IN A DEV OR TRIAL TENANT. DLP applies tenant-wide and can take up to 24 h. Scripts only touch objects that start with the prefix.
@{
    Prefix        = 'T1-18'
    TenantDomain  = 'YOUR-TENANT.onmicrosoft.com'
    OperatorUpn   = 'YOUR-ADMIN-UPN'          # the account you sign in with
    PilotUser     = 'YOUR-PILOT-USER-UPN'     # the device and Copilot policies apply to this one person
    PartnerDomain = 'YOUR-PARTNER-DOMAIN'     # a mail domain you own, standing in for the research partner

    # ── Step 1 · What counts as a formulation. Must match samples/ and sit-rulepack.xml.
    SitName  = 'T1-18 Formulation code'
    ManyFrom = 5                              # this many codes in one item = a whole recipe book: no override

    # ── Step 4 · Devices
    #   SiteGroup: a sensitive service domain group. This one is ready-made by Microsoft.
    SiteGroup   = 'Generative AI Websites'
    SiteGroupId = ''                          # leave empty: deploy.ps1 looks it up, or reuses it from the rule (guide Step 4).
    # THE BREAK-IT LINE (break-it.md): change 'Enable' to 'TestWithNotifications'.
    DevicesMode = 'Enable'                    # only used with -Enforce. Without -Enforce, everything is simulation.

    # ── Step 6 · Partner mail
    PartnerTag = '[Partner]'                  # in the subject: this mail goes out encrypted
    ExpiryDays = 7
}
