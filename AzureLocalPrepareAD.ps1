$userName = "azurelocaluser"
$ouPath = "OU=azurelocal,DC=demoad,DC=microsoft,DC=com"
$cred = get-Credential -UserName $userName -Message "Enter password"
New-HciAdObjectsPreCreation -AzureStackLCMUserCredential $cred -AsHciOUName $ouPath 
