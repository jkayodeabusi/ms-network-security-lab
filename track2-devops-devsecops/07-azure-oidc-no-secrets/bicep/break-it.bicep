// T2·07 BREAK IT · Trusts every repository in the organization. Run it only through scripts/break-it.ps1, which removes it again.
// Flexible federated credentials are a preview (facts E5). A normal credential can't hold a wildcard at all.
param identityName string

@description('For example repo:<org>@<org-id>/ , up to and including the slash')
param orgSubjectPrefix string
param ownerId string

resource deployer 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' existing = { name: identityName }

resource orgWide 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2025-01-31-preview' = {
  parent: deployer
  name: 'break-it-org-wide'
  properties: {
    issuer: 'https://token.actions.githubusercontent.com'
    audiences: ['api://AzureADTokenExchange']
    claimsMatchingExpression: {
      languageVersion: 1
      value: 'claims[\'sub\'] matches \'${orgSubjectPrefix}*\' and claims[\'repository_owner_id\'] eq \'${ownerId}\''
    }
  }
}
