<#
.SYNOPSIS
Instaluje i konfiguruje DHCP na kontrolerze domeny: autoryzacja w AD, zakres, opcje, rezerwacja, opóźniony start.

.DESCRIPTION
Odpowiada sekcji 4 runbooka. Opóźniony start usługi DHCP zapobiega sytuacji z zdarzeniami 1059 i 1046
(usługa startuje przed AD, nie znajduje katalogu i przestaje obsługiwać klientów).
Skrypt jest idempotentny: istniejące elementy pomija.

.PARAMETER DcDnsName
Pełna nazwa DNS serwera, np. dc01.ad.lab.test.

.PARAMETER DcIp
Adres IP serwera (będzie też serwerem DNS w opcjach zakresu).

.PARAMETER ScopeName
Nazwa zakresu, np. Lab.

.PARAMETER StartRange
Początek puli adresów.

.PARAMETER EndRange
Koniec puli adresów.

.PARAMETER Router
Brama domyślna rozdawana klientom (opcja 003).

.PARAMETER DnsDomain
Sufiks DNS dla klientów (opcja 015), np. ad.lab.test.

.PARAMETER ReservationName
Opcjonalnie: nazwa rezerwacji (wymaga też ReservationIp i ReservationMac).

.PARAMETER ReservationMac
Adres MAC bez dwukropków (AABBCCDDEEFF) lub z myślnikami (AA-BB-CC-DD-EE-FF).

.EXAMPLE
.\Install-LabDhcp.ps1 -DcDnsName dc01.ad.lab.test -DcIp 192.0.2.2 -ScopeName Lab `
    -StartRange 192.0.2.100 -EndRange 192.0.2.200 -Router 192.0.2.1 -DnsDomain ad.lab.test `
    -ReservationName WIN11-01 -ReservationIp 192.0.2.150 -ReservationMac AABBCCDDEEFF
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$DcDnsName,
    [Parameter(Mandatory)][string]$DcIp,
    [Parameter(Mandatory)][string]$ScopeName,
    [Parameter(Mandatory)][string]$StartRange,
    [Parameter(Mandatory)][string]$EndRange,
    [string]$SubnetMask = "255.255.255.0",
    [Parameter(Mandatory)][string]$Router,
    [Parameter(Mandatory)][string]$DnsDomain,
    [string]$LeaseDuration = "1.00:00:00",
    [string]$ReservationName,
    [string]$ReservationIp,
    [string]$ReservationMac
)

$ErrorActionPreference = "Stop"

# adres sieci (ScopeId) = adres początkowy AND maska
$ipBytes = [System.Net.IPAddress]::Parse($StartRange).GetAddressBytes()
$maskBytes = [System.Net.IPAddress]::Parse($SubnetMask).GetAddressBytes()
$scopeId = (0..3 | ForEach-Object { $ipBytes[$_] -band $maskBytes[$_] }) -join "."

if ($PSCmdlet.ShouldProcess("DHCP", "Instalacja roli")) {
    Install-WindowsFeature DHCP -IncludeManagementTools | Out-Null
    try { Add-DhcpServerSecurityGroup } catch { Write-Host "Grupy DHCP już istnieją, pomijam." }
}

# autoryzacja w AD
$authorized = Get-DhcpServerInDC | Where-Object { $_.DnsName -eq $DcDnsName }
if ($authorized) {
    Write-Host "Serwer $DcDnsName jest już autoryzowany w AD."
}
elseif ($PSCmdlet.ShouldProcess($DcDnsName, "Autoryzacja serwera DHCP w AD")) {
    Add-DhcpServerInDC -DnsName $DcDnsName -IPAddress $DcIp
}

# zakres i opcje
if (-not (Get-DhcpServerv4Scope -ScopeId $scopeId -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($scopeId, "Zakres $StartRange - $EndRange")) {
        Add-DhcpServerv4Scope -Name $ScopeName -StartRange $StartRange -EndRange $EndRange `
            -SubnetMask $SubnetMask -LeaseDuration ([TimeSpan]::Parse($LeaseDuration)) -State Active
    }
}
else {
    Write-Host "Zakres $scopeId już istnieje, pomijam."
}
if ($PSCmdlet.ShouldProcess($scopeId, "Opcje: router, DNS, domena")) {
    Set-DhcpServerv4OptionValue -ScopeId $scopeId -Router $Router -DnsServer $DcIp -DnsDomain $DnsDomain
}

# rezerwacja (opcjonalnie)
if ($ReservationName -and $ReservationIp -and $ReservationMac) {
    $mac = $ReservationMac -replace "[:\.]", "-"
    if ($mac -match "^[0-9A-Fa-f]{12}$") {
        $mac = (($mac -split "(..)") | Where-Object { $_ }) -join "-"
    }
    if ($PSCmdlet.ShouldProcess($ReservationIp, "Rezerwacja dla $mac")) {
        Add-DhcpServerv4Reservation -ScopeId $scopeId -IPAddress $ReservationIp -ClientId $mac -Name $ReservationName
    }
}

# opóźniony start (po AD DS) i restart usługi
if ($PSCmdlet.ShouldProcess("DHCPServer", "Automatyczny (opóźniony) start i restart usługi")) {
    sc.exe config DHCPServer start= delayed-auto | Out-Null
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12" -Name ConfigurationState -Value 2 -ErrorAction SilentlyContinue
    Restart-Service DHCPServer
}

Get-DhcpServerInDC
Get-DhcpServerv4Scope | Format-Table ScopeId, Name, StartRange, EndRange, State
