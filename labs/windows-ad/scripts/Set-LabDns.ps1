<#
.SYNOPSIS
Konfiguracja DNS po awansie na kontroler domeny: forwarder, strefa odwrotna, DNS karty na siebie.

.DESCRIPTION
Odpowiada sekcji 3.3 runbooka. Skrypt jest idempotentny: istniejącą strefę odwrotną pomija.
Rekord PTR dla serwera powstaje po ipconfig /registerdns (skrypt wywołuje rejestrację).

.PARAMETER Forwarder
Adres serwera DNS, do którego trafiają zapytania spoza strefy AD (np. router).

.PARAMETER ReverseNetworkId
Podsieć strefy odwrotnej w notacji CIDR, np. 192.0.2.0/24.

.PARAMETER InterfaceAlias
Karta sieciowa (domyślnie Ethernet).

.PARAMETER SetNicDnsToSelf
Ustawia DNS karty sieciowej na 127.0.0.1 (zalecane po awansie).

.EXAMPLE
.\Set-LabDns.ps1 -Forwarder 192.0.2.1 -ReverseNetworkId 192.0.2.0/24 -SetNicDnsToSelf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$Forwarder,
    [Parameter(Mandatory)][string]$ReverseNetworkId,
    [string]$InterfaceAlias = "Ethernet",
    [switch]$SetNicDnsToSelf
)

$ErrorActionPreference = "Stop"
Import-Module DnsServer

if ($SetNicDnsToSelf -and $PSCmdlet.ShouldProcess($InterfaceAlias, "DNS karty na 127.0.0.1")) {
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses "127.0.0.1"
}

if ($PSCmdlet.ShouldProcess("DNS Server", "Forwarder $Forwarder")) {
    Set-DnsServerForwarder -IPAddress $Forwarder
}

if ($PSCmdlet.ShouldProcess($ReverseNetworkId, "Strefa odwrotna (zintegrowana z AD, bezpieczne aktualizacje)")) {
    try {
        Add-DnsServerPrimaryZone -NetworkId $ReverseNetworkId -ReplicationScope Domain -DynamicUpdate Secure -ErrorAction Stop
    }
    catch {
        if ($_.Exception.Message -match "exist") {
            Write-Host "Strefa odwrotna dla $ReverseNetworkId już istnieje, pomijam."
        }
        else { throw }
    }
}

if ($PSCmdlet.ShouldProcess("DNS", "Rejestracja rekordów serwera")) {
    Register-DnsClient
    ipconfig /registerdns | Out-Null
    nltest /dsregdns | Out-Null
}

Get-DnsServerForwarder | Format-List IPAddress
Get-DnsServerZone | Format-Table ZoneName, ZoneType, IsDsIntegrated, IsReverseLookupZone
