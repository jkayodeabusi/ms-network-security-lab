// Step 6 · Just-in-time VM access (paid: Defender for Servers Plan 2).
// RDP stays denied, even to Bastion, until someone asks for a time-boxed opening.
param location string
param vmId string

resource jit 'Microsoft.Security/locations/jitNetworkAccessPolicies@2020-01-01' = {
  name: '${location}/jit-t113'
  kind: 'Basic'
  properties: {
    virtualMachines: [
      {
        id: vmId
        ports: [
          { number: 3389, protocol: 'TCP', allowedSourceAddressPrefix: '*', maxRequestAccessDuration: 'PT1H' }
        ]
      }
    ]
  }
}
