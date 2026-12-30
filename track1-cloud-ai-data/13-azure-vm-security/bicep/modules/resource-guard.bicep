// Step 5 · Resource Guard: the second key for destructive backup operations.
param location string
param tags object

resource guard 'Microsoft.DataProtection/resourceGuards@2024-04-01' = {
  name: 'guard-t113'
  location: location
  tags: tags
  properties: {}
}

output resourceGuardId string = guard.id
