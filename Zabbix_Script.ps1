$version = Read-Host "Ведите какой тип агента вы хотите установить: `r`n 1)Zabbix agent active VO `r`n 2)Zabbix agent active NO `r`n 3)Zabbix agent passive VO (dmz only) `r`n"


#создание локального пользователя и добавление в группы  
$op = Get-LocalUser | Where-Object {$_.Name -eq "ZabbixUser"}
if ( -not $op)
{
 $Secure_String_Pwd = ConvertTo-SecureString 'Eq!*V@T8y0z_.B:ZH' -AsPlainText -Force

 New-LocalUser "ZabbixUser" -Password $Secure_String_Pwd -Description "ZabbixMonitor"
 
 Set-LocalUser -Name "ZabbixUser" -PasswordNeverExpires:$true

  $leng = Get-ComputerInfo -Property OsLanguage | Format-List | Out-String
  $tt = switch($leng.Substring(17,5))
  {
   'ru-RU'{'пользователи журналов производительности'}
   'en-US'{'performance monitor users'}
   default {'Error'}
  }


  $ttt = switch($leng.Substring(17,5))
  {
   'ru-RU'{'Пользователи'}
   'en-US'{'Users'}
   default {'Error'}
  }

  sleep -Seconds 7

  Add-LocalGroupMember -Group $tt -Member "ZabbixUser"
  Add-LocalGroupMember -Group $ttt -Member "ZabbixUser"

}

#установка заббикса
$opp = Get-Service -Name "Zabbix Agent 2" -ErrorAction SilentlyContinue | select Status | Out-Null
if ( -not $opp)
{
switch ($version){
1 {msiexec /l*v log.txt /i zabbix_agent2.msi /qn SERVERACTIVE=owl.vertex.spb.ru,192.168.21.234 HostMetadataItem=system.uname SERVER=127.0.0.1; sleep -Seconds 7}
2 {msiexec /l*v log.txt /i zabbix_agent2.msi /qn SERVERACTIVE=owl2.vertex.spb.ru,10.1.25.39 HostMetadataItem=system.uname SERVER=127.0.0.1; sleep -Seconds 7}
3 {msiexec /l*v log.txt /i zabbix_agent2.msi /qn SERVER=owl.vertex.spb.ru,192.168.21.234 LISTENPORT=10050;  sleep -Seconds 7}
#4 {msiexec /l*v log.txt /i zabbix_agent2.msi /qn SERVER=owl2.vertex.spb.ru,10.1.25.39 LISTENPORT=10050; sleep -Seconds 7}
default { Write-Host "Неверные данные. Введите число от 1 до 4" }
}
}

#предоставление прав на папку заббикса
$acl = Get-Acl "C:\Program Files\Zabbix Agent 2";
$AccessRule = New-Object System.Security.AccessControl.FileSystemAccessRule ("ZabbixUser","FullControl","ContainerInherit,ObjectInherit","None","Allow")
$acl.SetAccessRule($AccessRule);
$acl | Set-Acl "C:\Program Files\Zabbix Agent 2";

#добавление локальных политик для пользователя вход как служба
$hostname = hostname
$UserOrGroup = "$hostname\ZabbixUser"

try {
    $null = ([System.Security.Principal.NTAccount]::new($UserOrGroup)).Translate([System.Security.Principal.SecurityIdentifier]).Value
}
catch {
    "The account [$UserOrGroup] does not exist." | Out-Default
    return $null
}

$tempConfigFile = "$env:TEMP\tempCfg.ini"
$tempDatabaseFile = "$env:TEMP\tempSdb.sdb"
$null = $(secedit /export /cfg $tempConfigFile)
$null = $(secedit /import /cfg $tempDatabaseFile /db $tempDatabaseFile)
$configIni = Get-Content $tempConfigFile
$originalString = ($configIni | Select-String "SeServiceLogonRight").ToString()
$replacementString = $originalString + ',' + $UserOrGroup
$configIni = $configIni.Replace($originalString, $replacementString)
$configIni | Out-File $tempConfigFile
secedit /configure /db $tempDatabaseFile /cfg $tempConfigFile /areas USER_RIGHTS

$tempConfigFile, $tempDatabaseFile | ForEach-Object {
    if (Test-Path $_) {
        Remove-Item -Path $_ -Force -Confirm:$false
    }
}

#установка пользователя на запуск службы
$User = Get-WMIObject Win32_Process|?{$_.name -eq 'zabbix_agent2.exe'}|%{$_.getowner().user}

if ($User -ne "ZabbixUser")
{

$name = "ZabbixUser" 
$args1 = (New-Object System.Security.Principal.NTAccount($name)).Translate([System.Security.Principal.SecurityIdentifier]).value
& ".\pss.bat" $args1

}
#Remove-Item -Recurse -Force c:\zabbix_inst
