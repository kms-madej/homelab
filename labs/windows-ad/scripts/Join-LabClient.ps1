<#
.SYNOPSIS
Dołącza klienta Windows do domeny labu (opcjonalnie do wskazanego OU) i zmienia nazwę komputera.

.DESCRIPTION
Odpowiada sekcji 5 runbooka. Przed dołączeniem skrypt sprawdza, czy klient rozwiązuje nazwę domeny
(DNS musi wskazywać na kontroler domeny, zwykle z DHCP) i czy jest łączność z DC.
Poświadczenia konta z prawem dołączania do domeny podaje się w oknie Get-Credential.
Uruchom jako administrator lokalny.

.EXAMPLE
.\Join-LabClient.ps1 -DomainName ad.lab.test -NewName WIN11-01 -OuPath "OU=Komputery,OU=Firma,DC=ad,DC=lab,DC=test" -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$DomainName,
    [string]$NewName,
    [string]$OuPath,
    [switch]$Restart
)

$ErrorActionPreference = "Stop"

if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) {
    Write-Warning "Komputer jest już w domenie."
    return
}

try { Resolve-DnsName -Name $DomainName -Type A -ErrorAction Stop | Out-Null }
catch { throw "Nie można rozwiązać $DomainName. Sprawdź DNS klienta (ipconfig /all) i DHCP." }

if (-not (Test-Connection -TargetName $DomainName -Count 1 -Quiet -ErrorAction SilentlyContinue)) {
    Write-Warning "Brak odpowiedzi na ping z $DomainName (ICMP może być blokowany), kontynuuję."
}

$cred = Get-Credential -Message "Konto z prawem dołączania komputerów do domeny"
$params = @{ DomainName = $DomainName; Credential = $cred }
if ($OuPath) { $params.OUPath = $OuPath }
if ($NewName) { $params.NewName = $NewName }

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Dołączenie do domeny $DomainName")) {
    Add-Computer @params
    if ($Restart) { Restart-Computer -Force }
    else { Write-Warning "Wymagany restart komputera." }
}
