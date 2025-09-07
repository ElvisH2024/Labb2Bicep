targetScope = 'resourceGroup'

param storageNamePrefix string
param location string
param storageKind string
param storageSku string
param tags object


var basePrefix = toLower(storageNamePrefix)
var alnumPrefix = replace(basePrefix, '[^a-z0-9]', '')
var safePrefix = take(alnumPrefix, 11)


var storageAccountName = '${safePrefix}${uniqueString(resourceGroup().id)}'

resource sa 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: storageSku
  }
  kind: storageKind
  tags: tags
}

output storageAccountName string = sa.name
output storageAccountId string = sa.id
