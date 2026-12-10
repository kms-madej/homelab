<#
.SYNOPSIS
Konfiguracja bazowa serwera labu: nazwa, statyczny IP, DNS, strefa czasowa, dysk danych.

.DESCRIPTION
Odpowiada sekcji 2.5 runbooka. Kroki są idempotentne: ponowne uruchomienie pomija to, co już ustawione.
Do czasu instalacji AD DS ustaw DNS na bramę lub zewnętrzny resolver. Po awansie na kontroler domeny
DNS karty ustawia skrypt Set-LabDns.ps1 (-SetNicDnsToSelf).
Uruchamiaj z konsoli maszyny (nie przez RDP), bo zmiana adresu IP zrywa połączenie sieciowe.

.PARAMETER ComputerName
Docelowa nazwa komputera, np. DC01.

.PARAMETER IPAddress
Statyczny adres IPv4 serwera.

.PARAMETER PrefixLength
Długość maski (domyślnie 24).

.PARAMETER Gateway
Brama domyślna.

.PARAMETER DnsServers
Serwery DNS (lista), np. brama i 1.1.1.1.

.PARAMETER InterfaceAlias
Nazwa karty sieciowej (domyślnie Ethernet).

.PARAMETER DataDiskNumber
Numer dysku danych z Get-Disk. Wartość -1 (domyślnie) pomija krok dysku.

.PARAMETER DataDriveLetter
Litera dla dysku danych (domyślnie F).

.PARAMETER Restart
Restartuje komputer po zmianie nazwy.

.EXAMPLE
.\Initialize-LabServer.ps1 -ComputerName DC01 -IPAddress 192.0.2.2 -Gateway 192.0.2.1 -DnsServers 192.0.2.1,1.1.1.1 -DataDiskNumber 1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$ComputerName,
    [Parameter(Mandatory)][string]$IPAddress,
    [int]$PrefixLength = 24,
    [Parameter(Mandatory)][string]$Gateway,
    [Parameter(Mandatory)][string[]]$DnsServers,
    [string]$InterfaceAlias = "Ethernet",
    [string]$TimeZoneId = "Central European Standard Time",
    [int]$DataDiskNumber = -1,
    [string]$DataDriveLetter = "F",
    [string]$DataVolumeLabel = "Dane",
    [switch]$Restart
)

$ErrorActionPreference = "Stop"

# --- adres IP ---
$hasIp = Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -eq $IPAddress }
if ($hasIp) {
    Write-Host "IP $IPAddress już ustawiony, pomijam."
}
elseif ($PSCmdlet.ShouldProcess($InterfaceAlias, "Statyczny IP $IPAddress/$PrefixLength, brama $Gateway")) {
    Set-NetIPInterface -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -Dhcp Disabled
    Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Remove-NetIPAddress -Confirm:$false
    Get-NetRoute -InterfaceAlias $InterfaceAlias -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue |
        Remove-NetRoute -Confirm:$false
    New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress $IPAddress -PrefixLength $PrefixLength -DefaultGateway $Gateway | Out-Null
}

# --- DNS ---
if ($PSCmdlet.ShouldProcess($InterfaceAlias, "DNS: $($DnsServers -join ', ')")) {
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses $DnsServers
}

# --- strefa czasowa ---
if ((Get-TimeZone).Id -ne $TimeZoneId) {
    if ($PSCmdlet.ShouldProcess("system", "Strefa czasowa $TimeZoneId")) {
        Set-TimeZone -Id $TimeZoneId
    }
}

# --- dysk danych ---
if ($DataDiskNumber -ge 0) {
    $disk = Get-Disk -Number $DataDiskNumber
    if ($disk.PartitionStyle -eq "RAW") {
        if ($PSCmdlet.ShouldProcess("Disk $DataDiskNumber", "Inicjalizacja GPT i formatowanie jako ${DataDriveLetter}:")) {
            Initialize-Disk -Number $DataDiskNumber -PartitionStyle GPT
            New-Partition -DiskNumber $DataDiskNumber -UseMaximumSize -DriveLetter $DataDriveLetter |
                Format-Volume -FileSystem NTFS -NewFileSystemLabel $DataVolumeLabel -Confirm:$false | Out-Null
        }
    }
    else {
        Write-Host "Dysk $DataDiskNumber jest już zainicjalizowany, pomijam."
    }
}

# --- nazwa komputera (na końcu, bo wymaga restartu) ---
if ($env:COMPUTERNAME -ne $ComputerName) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Zmiana nazwy na $ComputerName")) {
        Rename-Computer -NewName $ComputerName -Force
        if ($Restart) { Restart-Computer -Force }
        else { Write-Warning "Zmiana nazwy wymaga restartu komputera." }
    }
}
else {
    Write-Host "Nazwa komputera już ustawiona na $ComputerName."
}
