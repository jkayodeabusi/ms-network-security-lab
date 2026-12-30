# Copy this file to config.local.psd1 and fill in your own values. That copy is git-ignored, so it never gets pushed.
@{
    TenantId    = 'YOUR-TENANT-ID'                 # Entra admin center > Overview
    UpnSuffix   = 'YOUR-TENANT.onmicrosoft.com'
    OperatorUpn = 'YOUR-ADMIN-UPN'                 # the account you sign in with
    LicenseSku  = 'SPE_E5'                         # or ENTERPRISEPREMIUM (Office 365 E5)
}
