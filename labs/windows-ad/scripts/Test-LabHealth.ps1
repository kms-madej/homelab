<#
.SYNOPSIS
Szybki test zdrowia labu (PASS/FAIL) na kontrolerze domeny albo kliencie. Tylko odczyt.

.DESCRIPTION
Odpowiada "drabince debugowania" z runbooka: sieć, DNS, usługi, DHCP, domena, GPO.
Rola maszyny jest wykrywana automatycznie (Win32_ComputerSystem.DomainRole).
Wynik: tabela, kod wyjścia 0 gdy wszystko PASS, 1 gdy jest jakikolwiek FAIL.

.PARAMETER DomainName
Nazwa domeny, domyślnie wykrywana z komputera.

.EXAMPLE
.\Test-LabHealth.ps1
#>
[CmdletBinding()]
param(
    [string]$DomainName = (Get-CimInstance Win32_ComputerSystem).Domain
)

$results = New-Object System.Collections.Generic.List[object]
function Add-Check {
    param([string]$Name, [scriptblock]$Test)
    try {
        $out = & $Test
        $ok = [bool]$out
        $detail = if ($out -is [string]) { $out } else { "" }
    }
    catch { $ok = $false; $detail = $_.Exception.Message }
    $results.Add([pscustomobject]@{ Check = $Name; Result = $(if ($ok) { "PASS" } else { "FAIL" }); Detail = $detail })
}

$role = (Get-CimInstance Win32_ComputerSystem).DomainRole   # 3=member server, 4/5=DC, 1=member workstation
$isDc = $role -ge 4

Add-Check "Karta sieciowa ma adres IPv4 (nie APIPA)" {
    $ip = Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike "169.254.*" -and $_.IPAddress -ne "127.0.0.1" }
    if ($ip) { "ok" } else { $false }
}
Add-Check "Brama domyślna istnieje" {
    if (Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue) { "ok" } else { $false }
}
Add-Check "DNS rozwiązuje domenę ($DomainName)" {
    if (Resolve-DnsName $DomainName -ErrorAction Stop) { "ok" }
}
Add-Check "Rekordy SRV kontrolera (_ldap._tcp.dc._msdcs)" {
    if (Resolve-DnsName "_ldap._tcp.dc._msdcs.$DomainName" -Type SRV -ErrorAction Stop) { "ok" }
}
Add-Check "Czas: usługa W32Time działa" {
    if ((Get-Service W32Time).Status -eq "Running") { "ok" } else { $false }
}

if ($isDc) {
    foreach ($svc in "NTDS", "DNS", "Netlogon", "KDC", "DFSR") {
        Add-Check "Usługa $svc działa" {
            if ((Get-Service $svc -ErrorAction Stop).Status -eq "Running") { "ok" } else { $false }
        }
    }
    Add-Check "DHCP: usługa działa" {
        if ((Get-Service DHCPServer -ErrorAction Stop).Status -eq "Running") { "ok" } else { $false }
    }
    Add-Check "DHCP: serwer autoryzowany w AD (zdarzenia 1059/1046 gdy nie)" {
        $self = [System.Net.Dns]::GetHostEntry($env:COMPUTERNAME).HostName
        if (Get-DhcpServerInDC | Where-Object { $_.DnsName -eq $self }) { "ok" } else { $false }
    }
    Add-Check "DHCP: tryb startu usługi to opóźniony (delayed-auto)" {
        if ((sc.exe qc DHCPServer) -match "DELAYED") { "ok" } else { $false }
    }
    Add-Check "DHCP: aktywny zakres istnieje" {
        if (Get-DhcpServerv4Scope | Where-Object State -eq "Active") { "ok" } else { $false }
    }
    Add-Check "dcdiag /test:Advertising i Services" {
        $o = dcdiag /test:Advertising /test:Services 2>&1 | Out-String
        if ($o -match "passed test Advertising" -and $o -notmatch "failed test") { "ok" } else { $false }
    }
    Add-Check "Udział SMB 'Dane' istnieje" {
        if (Get-SmbShare -Name Dane -ErrorAction Stop) { "ok" }
    }
}
else {
    Add-Check "Komputer w domenie" {
        if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) { "ok" } else { $false }
    }
    Add-Check "Kanał bezpieczny z DC (Test-ComputerSecureChannel)" {
        if (Test-ComputerSecureChannel) { "ok" } else { $false }
    }
    Add-Check "Znaleziono kontroler domeny (nltest /dsgetdc)" {
        if ((nltest /dsgetdc:$DomainName 2>&1 | Out-String) -match "DC:") { "ok" } else { $false }
    }
    Add-Check "Dostęp do udziału Dane" {
        $dc = ((nltest /dsgetdc:$DomainName 2>&1 | Out-String) -split "\r?\n" | Where-Object { $_ -match "DC:" } | Select-Object -First 1) -replace ".*DC:\\\\", ""
        if ($dc -and (Test-Path "\\$($dc.Trim())\Dane")) { "ok" } else { $false }
    }
    Add-Check "Polityki GPO stosowane (gpresult /r)" {
        if ((gpresult /r 2>&1 | Out-String) -match "Applied Group Policy Objects|Zastosowane obiekty zasad grupy") { "ok" } else { $false }
    }
}

$results | Format-Table -AutoSize
$failed = @($results | Where-Object Result -eq "FAIL").Count
Write-Host ("PASS: {0}  FAIL: {1}" -f ($results.Count - $failed), $failed)
if ($failed -gt 0) { exit 1 } else { exit 0 }
