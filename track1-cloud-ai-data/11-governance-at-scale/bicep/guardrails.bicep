// T1·11 · Definitions and the audit assignment, at the top management group.
targetScope = 'managementGroup'

param allowedLocations array
param approvedModelAssetIds array
param approvedModelNames array

var builtIn = '/providers/Microsoft.Authorization/policyDefinitions'

// Step 3 · Custom definition: a resource group with no owner tag
resource ownerTag 'Microsoft.Authorization/policyDefinitions@2023-04-01' = {
  name: 't111-rg-needs-owner'
  properties: {
    displayName: 'T1-11 Resource groups need an owner tag'
    policyType: 'Custom'
    mode: 'All'
    parameters: { effect: { type: 'String', allowedValues: ['Audit', 'Deny'], defaultValue: 'Audit' } }
    policyRule: {
      if: {
        allOf: [
          { field: 'type', equals: 'Microsoft.Resources/subscriptions/resourceGroups' }
          { field: 'tags[\'owner\']', exists: 'false' }
        ]
      }
      then: { effect: '[parameters(\'effect\')]' }
    }
  }
}

// Step 3 · Second custom definition, on the Azure Resource Manager request itself. The built-in model
// rule did not stop CLI deployments on the 2026-12-30 live run, so this one does the refusing.
resource modelNames 'Microsoft.Authorization/policyDefinitions@2023-04-01' = {
  name: 't111-model-names'
  properties: {
    displayName: 'T1-11 Only approved AI model names'
    policyType: 'Custom'
    mode: 'All'
    parameters: {
      effect: { type: 'String', allowedValues: ['Audit', 'Deny'], defaultValue: 'Audit' }
      names: { type: 'Array', defaultValue: [] }
    }
    policyRule: {
      if: {
        allOf: [
          { field: 'type', equals: 'Microsoft.CognitiveServices/accounts/deployments' }
          { field: 'Microsoft.CognitiveServices/accounts/deployments/model.name', notIn: '[parameters(\'names\')]' }
        ]
      }
      then: { effect: '[parameters(\'effect\')]' }
    }
  }
}

// Step 4 · One initiative, one effect switch per rule
resource guardrails 'Microsoft.Authorization/policySetDefinitions@2023-04-01' = {
  name: 't111-guardrails'
  properties: {
    displayName: 'T1-11 Guardrails'
    policyType: 'Custom'
    parameters: {
      effect: { type: 'String', allowedValues: ['Audit', 'Deny'], defaultValue: 'Audit' }
      locations: { type: 'Array' }
      models: { type: 'Array' }
      names: { type: 'Array', defaultValue: [] }
    }
    policyDefinitions: [
      {
        policyDefinitionReferenceId: 'storageNoPublic'
        policyDefinitionId: '${builtIn}/4fa4b6c0-31ca-4c0d-b10d-24b96f62a751'
        parameters: { effect: { value: '[parameters(\'effect\')]' } }
      }
      {
        policyDefinitionReferenceId: 'allowedLocations'
        policyDefinitionId: '${builtIn}/e56962a6-4747-49cd-b67b-bf8b01975c4c'
        parameters: {
          effect: { value: '[parameters(\'effect\')]' }
          listOfAllowedLocations: { value: '[parameters(\'locations\')]' }
        }
      }
      {
        policyDefinitionReferenceId: 'approvedModels'
        policyDefinitionId: '${builtIn}/aafe3651-cb78-4f68-9f81-e7e41509110f'
        parameters: {
          effect: { value: '[parameters(\'effect\')]' }
          allowedPublishers: { value: [] }
          allowedAssetIds: { value: '[parameters(\'models\')]' }
        }
      }
      {
        policyDefinitionReferenceId: 'approvedModelNames'
        policyDefinitionId: modelNames.id
        parameters: {
          effect: { value: '[parameters(\'effect\')]' }
          names: { value: '[parameters(\'names\')]' }
        }
      }
      {
        policyDefinitionReferenceId: 'sqlAuditing'
        policyDefinitionId: '${builtIn}/a6fb4358-5bf4-4ad7-ba82-2cd2f41ce5e9'
      }
      {
        policyDefinitionReferenceId: 'ownerTag'
        policyDefinitionId: ownerTag.id
      }
    ]
  }
}

// Step 5 · Audit at the top: reports everything, blocks nothing
resource audit 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 't111-audit'
  properties: {
    displayName: 'T1-11 Guardrails (audit)'
    policyDefinitionId: guardrails.id
    parameters: {
      effect: { value: 'Audit' }
      locations: { value: allowedLocations }
      models: { value: approvedModelAssetIds }
      names: { value: approvedModelNames }
    }
  }
}

output initiativeId string = guardrails.id
