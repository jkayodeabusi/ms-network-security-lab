// Step 6 · Network security perimeter around Storage and Key Vault. No access rules: nothing public gets in.
// SQL is left out on purpose: its perimeter support was still in preview when this was written (facts.md).
param location string
param resourceIds string[]

resource nsp 'Microsoft.Network/networkSecurityPerimeters@2023-08-01-preview' = {
  name: 'nsp-t109'
  location: location
  properties: {}
}

resource profile 'Microsoft.Network/networkSecurityPerimeters/profiles@2023-08-01-preview' = {
  parent: nsp
  name: 'data'
  location: location
}

resource associations 'Microsoft.Network/networkSecurityPerimeters/resourceAssociations@2023-08-01-preview' = [
  for (id, i) in resourceIds: {
    parent: nsp
    name: 'assoc-${i}'
    location: location
    properties: {
      privateLinkResource: { id: id }
      profile: { id: profile.id }
      accessMode: 'Enforced'
    }
  }
]
