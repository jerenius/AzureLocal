$Subscription = "2dfa04e8-0f57-4389-8651-0000000000"
$resourceGroup = "rg-azurelocal"
$Tenant = "bdcbe02c-cdb5-4f5d-87f1-1111111111"
$region = "westeurope"
Connect-AzAccount -SubscriptionId $Subscription -TenantId $Tenant -DeviceCode

$token = (Get-AzAccessToken -AsSecureString).Token

$id = (Get-AzContext).Account.Id

Invoke-AzStackHciArcInitialization -SubscriptionID $Subscription -ResourceGroup $resourceGroup -TenantID $Tenant -Region $region -Cloud "AzureCloud" -ArmAccessToken $token -AccountID $id