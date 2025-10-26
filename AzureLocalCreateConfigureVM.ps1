$vmName = "KLVAZL" #Name of the new VM
$vmSwitch = "AzLocal" #Name of the virtual switch
$extAdapter = "eth1" #External adapter to be attached to virtual switch 
$vlanNID = 6 #VLAN for VM network adapters
$installImage = "D:\iso\AzureLocal24H2.26100.1742.LCM.12.2510.0.3160.x64.en-us.iso" #Path to the install image
$vmPath = "d:\vm\$vmName" #Path for VM creation
$diskNumber = 6 #Number of datadisks to create
$nicNumber = 4 #Number of nics to create
$primaryInt = "eth0" #Set primary nic on the virtual machine
$primaryIntIPAddress = "10.0.6.55" # Set ip address
$primaryIntPrefix = "24" #Set prefixleght for the ip address
$primaryIntDefaultGW = "10.0.6.1" #Set default gw
$primaryIntDns = "10.0.6.10" #Set DNS Server (AD DS Domain Controller)


New-VMSwitch -Name $vmSwitch -NetAdapterName $extAdapter -AllowManagementOS $false

New-VM -Name $vmName -Generation 2 -MemoryStartupBytes 32000MB -SwitchName $vmSwitch -Path $vmPath -NewVHDPath $vmPath\$vmName-OS.vhdx -NewVHDSizeBytes 200000MB
Set-VM -Name $vmName -ProcessorCount 4 -AutomaticCheckpointsEnabled $false -CheckpointType Disabled
Add-VMDvdDrive -VMName $vmName -Path $installImage
$DVDDrive = Get-VMDvdDrive -VMName $vmName
Set-VMFirmware -BootOrder $DVDDrive -VMName $vmName
Set-VMProcessor -VMName $vmName -ExposeVirtualizationExtensions $true


$owner = Get-HgsGuardian UntrustedGuardian
$KeyProtector = New-HgsKeyProtector -Owner $owner -AllowUntrustedRoot
Set-VMKeyProtector -VMName  $vmName -KeyProtector $KeyProtector.RawData
Enable-VMTPM -VMName $vmName
# remove Network Interface (we'll deploy new interfaces later)
Get-VmNetworkAdapter -VmName $vmName|Remove-VMNetworkAdapter

# Install Azure Stack HCI OS from ISO

# Add network interfaces
for ($i = 0; $i -le $nicNumber-1; $i++)
{
    Add-VmNetworkAdapter -VmName $vmName -Name "eth$i" -SwitchName $vmSwitch
}

Get-VmNetworkAdapter -VmName $vmName |Set-VmNetworkAdapter -MacAddressSpoofing On
Get-VmNetworkAdapter -VmName $vmName |Set-VMNetworkAdapterVlan -Access -VlanId $vlanNID

# Add local storage for storage spaces direct
for ($i = 1; $i -le $diskNumber; $i++)
{
    new-vhd -Path "$vmPath\$vmName-data$i.vhdx" -SizeBytes 1024GB -Dynamic
    Add-VMHardDiskDrive -VMName $vmName -Path "$vmPath\$vmName-data$i.vhdx"
}

$cred = get-Credential -UserName administrator -Message "Enter password" # get credentials of the VM admin
$mac= @()
for ($i = 0; $i -le $nicNumber-1; $i++)
{
  $nic = Get-VMNetworkAdapter -VMName $vmName -Name "eth$i"
  $mac +=  @($nic.MacAddress|ForEach-Object{($_.Insert(2,"-").Insert(5,"-").Insert(8,"-").Insert(11,"-").Insert(14,"-"))-join " "})
  Invoke-Command -VMName $vmName -Credential $cred -ScriptBlock { param($mac,$i) 
    $nic=Get-NetAdapter -Physical |  Where-Object {$_.MacAddress -eq $mac }| Rename-NetAdapter -NewName "eth$i" | Set-NetAdapter -InterfaceAlias "eth$i"
    Set-NetIPInterface -InterfaceAlias "eth$i" -Dhcp Disabled

    } -ArgumentList $mac[$i],$i
}



# Set static IP address on primary NIC
Invoke-Command -VMName $vmName -Credential $cred -ScriptBlock { param($primaryInt,$primaryIntIPAddress,$primaryIntPrefix,$primaryIntDefaultGW,$primaryIntDns,$vmName)
  New-NetIPAddress -InterfaceAlias $primaryInt -IPAddress $primaryIntIPAddress -PrefixLength $primaryIntPrefix -AddressFamily IPv4 -DefaultGateway $primaryIntDefaultGW
  Set-DnsClientServerAddress -InterfaceAlias $primaryInt -ServerAddresses $primaryIntDns
  Rename-Computer -newname $vmName -force -restart
} -ArgumentList $primaryInt,$primaryIntIPAddress,$primaryIntPrefix,$primaryIntDefaultGW,$primaryIntDns,$vmName



