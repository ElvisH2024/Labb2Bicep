targetScope = 'resourceGroup'

param orgPrefix string
param studentName string
@allowed(['dev','test','prod'])
param environment string
param location string
param tags object

param storageKind string
param storageSku string
param appServicePlanSkuName string
param appServicePlanSkuTier string

param enableKeyVault bool
param keyVaultSkuName string
param kvSecretName string
@secure()
param kvSecretValue string

param enableAutoscale bool
param autoscaleMinCapacity int
param autoscaleDefaultCapacity int
param autoscaleMaxCapacity int

var planName = 'asp-${studentName}-${environment}'
var webAppName = 'app-${studentName}-${environment}'
var storageNamePrefix = 'st${studentName}${environment}'
var commonTags = union(tags, { environment: environment })
var autoscaleName = 'autoscale-${studentName}-${environment}'

module storage './modules/storage.bicep' = {
  name: 'storage-${environment}'
  params: {
    storageNamePrefix: storageNamePrefix
    location: location
    storageKind: storageKind
    storageSku: storageSku
    tags: commonTags
  }
}

module app './modules/appservice.bicep' = {
  name: 'app-${environment}'
  params: {
    planName: planName
    webAppName: webAppName
    location: location
    skuName: appServicePlanSkuName
    skuTier: appServicePlanSkuTier
    tags: commonTags
    httpsOnly: true
    enableManagedIdentity: enableKeyVault
    enableKvReference: enableKeyVault
    kvVaultName: enableKeyVault ? 'kv-${studentName}-${environment}' : ''
    kvSecretName: enableKeyVault ? kvSecretName : ''
  }
}

resource kv 'Microsoft.KeyVault/vaults@2023-02-01' = if (enableKeyVault) {
  name: 'kv-${studentName}-${environment}'
  location: location
  tags: commonTags
  properties: {
    tenantId: tenant().tenantId
    sku: { family: 'A', name: keyVaultSkuName }
    enableRbacAuthorization: false
    enabledForTemplateDeployment: true
    accessPolicies: []
    publicNetworkAccess: 'Enabled'
  }
}

resource secret 'Microsoft.KeyVault/vaults/secrets@2023-02-01' = if (enableKeyVault) {
  name: '${kv.name}/${kvSecretName}'
  properties: { value: kvSecretValue }
}

resource kvPolicy 'Microsoft.KeyVault/vaults/accessPolicies@2019-09-01' = if (enableKeyVault) {
  name: '${kv.name}/add'
  properties: {
    accessPolicies: [
      {
        tenantId: tenant().tenantId
        objectId: app.outputs.principalId
        permissions: { secrets: ['get','list'] }
      }
    ]
  }
  dependsOn: [ kv, secret ]
}

resource autoscale 'Microsoft.Insights/autoscalesettings@2015-04-01' = if (enableAutoscale) {
  name: autoscaleName
  location: location
  tags: commonTags
  properties: {
    name: autoscaleName
    enabled: true
    targetResourceUri: app.outputs.planId
    profiles: [
      {
        name: 'default'
        capacity: {
          minimum: string(autoscaleMinCapacity)
          default: string(autoscaleDefaultCapacity)
          maximum: string(autoscaleMaxCapacity)
        }
        rules: [
          {
            metricTrigger: {
              metricName: 'CpuPercentage'
              metricResourceUri: app.outputs.planId
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT10M'
              timeAggregation: 'Average'
              operator: 'GreaterThan'
              threshold: 70
            }
            scaleAction: { direction: 'Increase', type: 'ChangeCount', value: '1', cooldown: 'PT5M' }
          }
          {
            metricTrigger: {
              metricName: 'CpuPercentage'
              metricResourceUri: app.outputs.planId
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT10M'
              timeAggregation: 'Average'
              operator: 'LessThan'
              threshold: 30
            }
            scaleAction: { direction: 'Decrease', type: 'ChangeCount', value: '1', cooldown: 'PT5M' }
          }
        ]
      }
    ]
  }
}

output webAppUrl string = app.outputs.defaultHostName
output storageAccountName string = storage.outputs.storageAccountName
