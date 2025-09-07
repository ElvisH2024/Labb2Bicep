targetScope = 'resourceGroup'

param planName string
param webAppName string
param location string
param skuName string
param skuTier string
param tags object
param httpsOnly bool
param enableManagedIdentity bool
param enableKvReference bool
param kvVaultName string
param kvSecretName string

var appSettings = enableKvReference ? [
  {
    name: 'MY_SECRET'
    value: '@Microsoft.KeyVault(VaultName=${kvVaultName};SecretName=${kvSecretName})'
  }
] : []

resource plan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: planName
  location: location
  kind: 'app'
  sku: {
    name: skuName
    tier: skuTier
    capacity: 1
  }
  tags: tags
}

resource app 'Microsoft.Web/sites@2023-01-01' = {
  name: webAppName
  location: location
  kind: 'app'
  identity: enableManagedIdentity ? { type: 'SystemAssigned' } : null
  properties: {
    serverFarmId: plan.id
    httpsOnly: httpsOnly
    siteConfig: {
      appSettings: appSettings
      alwaysOn: skuTier != 'Free'
    }
  }
  tags: tags
}

output defaultHostName string = 'https://${app.properties.defaultHostName}'
output planId string = plan.id
output principalId string = enableManagedIdentity ? app.identity.principalId : ''
output webAppName string = app.name
