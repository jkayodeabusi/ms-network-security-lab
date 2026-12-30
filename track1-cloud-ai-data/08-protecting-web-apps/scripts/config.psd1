# T1·08 · every value the lab uses lives here. Put your real values in config.local.psd1 (git-ignored).
@{
    Prefix         = 't108'
    SubscriptionId = 'YOUR-SUBSCRIPTION-ID'     # a test subscription
    ResourceGroup  = 'rg-t108-webshop'
    Location       = 'swedencentral'

    # ── Step 2 · Geo rule. Empty = off. Two-letter codes, for example @('GB','US'). Include your own.
    AllowedCountries = @()
    LoginPerMinute   = 100                       # per client IP, per edge location

    # ── Steps 3 and 5 · the origin lock-down. THE BREAK-IT LINES (break-it.md): set them to $false, one at a time.
    LockOrigin  = $true                          # Step 3: the shop has no public endpoint
    OriginRules = $true                          # Step 5: the second lock (our Front Door only)

    # ── Paid extras, off by default (list prices in the README)
    EnablePortal   = $false                      # Step 4: Application Gateway WAF_v2
    EnableApi      = $false                      # Step 6: API Management BasicV2
    EnableDdosIp   = $false                      # Step 7: DDoS IP Protection on the gateway's public IP (needs EnablePortal)
    PublisherEmail = 'YOUR-EMAIL'                # API Management needs one; only used with EnableApi
}
