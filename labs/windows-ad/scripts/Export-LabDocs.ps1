<#
.SYNOPSIS
Zbiera wyniki poleceń z labu AD do plików tekstowych i anonimizuje je do dokumentacji.

.DESCRIPTION
Skrypt tylko czyta (Get-*, ipconfig, icacls, gpresult). Nie zmienia konfiguracji i nie zapisuje haseł.
Na kontrolerze domeny zbiera dane z sekcji 2-9 runbooka, na kliencie dane z sekcji 5 i 8.
Wyniki trafiają do katalogu OutDir (osobny plik na temat) i do archiwum .zip.
Anonimizacja zamienia: prawdziwy prefiks podsieci na adresy przykładowe, adresy MAC, SID-y,
adresy IPv6 link-local oraz wartości DUID/IAID.
Po zakończeniu skrypt wypisuje adresy IPv4, które nie wyglądają na przykładowe, do ręcznej kontroli.

.PARAMETER RealSubnetPrefix
Prawdziwy prefiks podsieci labu, np. "x.x.x." (z kropką na końcu). Podawany tylko przy uruchomieniu,
nie zapisuj go w skrypcie ani w repo.

.PARAMETER DocSubnetPrefix
Prefiks adresów przykładowych użytych w dokumentacji (domyślnie 192.0.2.).

.PARAMETER OutDir
Katalog wyników (domyślnie C:\LabExport).

.PARAMETER DataDrive
Litera dysku z danymi (domyślnie F:).

.EXAMPLE
.\Export-LabDocs.ps1 -RealSubnetPrefix "x.x.x."
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$RealSubnetPrefix,
    [string]$DocSubnetPrefix = "192.0.2.",
    [string]$OutDir = "C:\LabExport",
    [string]$DataDrive = "F:"
)

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$script:AllText = New-Object System.Text.StringBuilder

function Protect-Text {
    param([string]$Text)
    $t = $Text.Replace($RealSubnetPrefix, $DocSubnetPrefix)
    $t = [regex]::Replace($t, '(?i)\b([0-9a-f]{2}[-:]){5}[0-9a-f]{2}\b', 'AA-BB-CC-DD-EE-FF')
    $t = [regex]::Replace($t, 'S-1-5-21-\d+-\d+-\d+', 'S-1-5-21-1111111111-2222222222-3333333333')
    $t = [regex]::Replace($t, '(?i)fe80::[0-9a-f:]+(%\d+)?', 'fe80::xxxx')
    $t = [regex]::Replace($t, '(?im)^(.*(DUID|IAID).*:).*$', '$1 <ukryte>')
    return $t
}

function Save-Output {
    param([string]$Name, [scriptblock]$Command)
    try {
        $raw = (& $Command | Out-String -Width 200)
        $text = Protect-Text $raw
    } catch {
        $text = "BLAD: $($_.Exception.Message)"
    }
    $path = Join-Path $OutDir "$Name.txt"
    Set-Content -Path $path -Value $text -Encoding UTF8
    [void]$script:AllText.AppendLine($text)
    Write-Host "OK  $Name"
}

$role = (Get-CimInstance Win32_ComputerSystem).DomainRole   # 4 i 5 = kontroler domeny
$isDC = ($role -ge 4)
Write-Host "Rola maszyny: $(if ($isDC) {'kontroler domeny'} else {'klient / serwer czlonkowski'})"

# ---------- wspolne ----------
Save-Output "01-system" {
    hostname
    ipconfig /all
    Get-Volume | Format-Table DriveLetter, FileSystemLabel, FileSystem, Size, SizeRemaining
}

if ($isDC) {
    Import-Module ActiveDirectory -ErrorAction SilentlyContinue
    $base = (Get-ADDomain).DistinguishedName

    # ---------- sekcja 3: AD DS i DNS ----------
    Save-Output "03-ad-domena" {
        Get-ADDomain | Format-List Name, DNSRoot, NetBIOSName, DomainMode, PDCEmulator, RIDMaster, InfrastructureMaster
        Get-ADForest | Format-List Name, ForestMode, Domains, GlobalCatalogs
        Get-Service ADWS, DNS, Netlogon, KDC | Format-Table Name, Status
        netdom query fsmo
        w32tm /query /status
    }
    Save-Output "03-dcdiag-podsumowanie" {
        dcdiag | Select-String -Pattern "passed test|failed test"
    }
    Save-Output "03-dns" {
        Get-DnsServerZone | Format-Table ZoneName, ZoneType, IsDsIntegrated, IsReverseLookupZone
        Get-DnsServerForwarder | Format-List IPAddress
    }

    # ---------- sekcja 4: DHCP ----------
    Save-Output "04-dhcp" {
        Get-DhcpServerInDC
        Get-DhcpServerv4Scope | Format-List ScopeId, Name, StartRange, EndRange, SubnetMask, LeaseDuration, State
        Get-DhcpServerv4Scope | ForEach-Object { Get-DhcpServerv4OptionValue -ScopeId $_.ScopeId | Format-Table OptionId, Name, Value }
        Get-DhcpServerv4Scope | ForEach-Object { Get-DhcpServerv4Reservation -ScopeId $_.ScopeId | Format-Table Name, IPAddress, ClientId }
        Get-DhcpServerv4Scope | ForEach-Object { Get-DhcpServerv4Lease -ScopeId $_.ScopeId | Format-Table IPAddress, HostName, ClientId, AddressState }
    }

    # ---------- sekcje 5-6: komputery, OU, uzytkownicy, grupy ----------
    Save-Output "05-komputery-ad" {
        Get-ADComputer -Filter * | Sort-Object Name | Format-Table Name, Enabled, DistinguishedName
    }
    Save-Output "06-ou" {
        Get-ADOrganizationalUnit -Filter * | Sort-Object DistinguishedName | Format-Table Name, DistinguishedName
    }
    Save-Output "06-uzytkownicy" {
        Get-ADUser -Filter * -SearchBase "OU=Uzytkownicy,OU=Firma,$base" | Sort-Object DistinguishedName |
            Format-Table Name, SamAccountName, Enabled, DistinguishedName
    }
    Save-Output "06-grupy-i-czlonkowie" {
        Get-ADGroup -Filter * -SearchBase "OU=Grupy,OU=Firma,$base" | Sort-Object Name | ForEach-Object {
            "== $($_.Name) ($($_.GroupScope))"
            Get-ADGroupMember $_ | Sort-Object Name | ForEach-Object { "   $($_.Name)" }
        }
    }
    Save-Output "06-delegacja-helpdesk" {
        dsacls "OU=Sprzedaz,OU=Uzytkownicy,OU=Firma,$base" | Select-String -Pattern "GG_Helpdesk" -Context 0, 2
    }

    # ---------- sekcja 7: udzial i NTFS ----------
    Save-Output "07-udzial-i-ntfs" {
        Get-SmbShare -Name Dane | Format-List Name, Path, FolderEnumerationMode
        Get-SmbShareAccess -Name Dane | Format-Table AccountName, AccessControlType, AccessRight
        foreach ($f in "Dane", "Dane\IT", "Dane\Ksiegowosc", "Dane\Sprzedaz", "Dane\Wspolny") {
            "--- $DataDrive\$f"
            icacls "$DataDrive\$f"
        }
    }

    # ---------- sekcja 8: GPO ----------
    Save-Output "08-polityka-hasel" {
        Get-ADDefaultDomainPasswordPolicy | Format-List
        Get-ADFineGrainedPasswordPolicy -Filter * | Format-List Name, Precedence, MinPasswordLength, ComplexityEnabled, LockoutThreshold, LockoutDuration, MaxPasswordAge
    }
    Save-Output "08-gpo-lista-i-linki" {
        Get-GPO -All | Sort-Object DisplayName | Format-Table DisplayName, GpoStatus, CreationTime
        foreach ($target in @($base) + (Get-ADOrganizationalUnit -Filter * | ForEach-Object { $_.DistinguishedName })) {
            $gi = Get-GPInheritance -Target $target
            if ($gi.GpoLinks) {
                "== $target"
                $gi.GpoLinks | ForEach-Object { "   $($_.DisplayName)  Enabled=$($_.Enabled)  Enforced=$($_.Enforced)" }
            }
        }
    }
    # raporty HTML poszczegolnych GPO (po anonimizacji)
    try {
        foreach ($gpo in Get-GPO -All) {
            $file = Join-Path $OutDir ("08-gpo-raport-" + ($gpo.DisplayName -replace '[^\w\-]', '_') + ".html")
            Get-GPOReport -Guid $gpo.Id -ReportType Html -Path $file
            $html = Get-Content -Path $file -Raw -Encoding UTF8
            Set-Content -Path $file -Value (Protect-Text $html) -Encoding UTF8
            Write-Host "OK  $(Split-Path $file -Leaf)"
        }
    } catch { Write-Host "BLAD raportow GPO: $($_.Exception.Message)" }

    # ---------- sekcja 9: drukarki ----------
    Save-Output "09-drukarki" {
        Get-Printer | Format-Table Name, DriverName, PortName, Shared, ShareName, Published
    }
}
else {
    # ---------- klient: sekcje 5 i 8 ----------
    Save-Output "05-klient-domena" {
        whoami
        "USERDOMAIN=$env:USERDOMAIN"
        nltest /dsgetdc:$((Get-CimInstance Win32_ComputerSystem).Domain)
        "Test-ComputerSecureChannel: $(Test-ComputerSecureChannel)"
    }
    Save-Output "06-klient-grupy-tokenu" { whoami /groups }
    Save-Output "08-klient-gpresult" { gpresult /r }
    Save-Output "08-klient-dyski-sieciowe" {
        net use
        Get-PSDrive -PSProvider FileSystem | Format-Table Name, Root, DisplayRoot
    }
    Save-Output "09-klient-drukarki" { Get-Printer | Format-Table Name, DriverName, PortName }
}

# ---------- kontrola anonimizacji ----------
$ips = [regex]::Matches($script:AllText.ToString(), '\b(?:\d{1,3}\.){3}\d{1,3}\b') |
    ForEach-Object { $_.Value } | Sort-Object -Unique |
    Where-Object { $_ -notmatch '^(192\.0\.2\.|127\.|0\.|255\.|169\.254\.)' }
if ($ips) {
    Write-Host ""
    Write-Host "UWAGA: w wynikach zostaly adresy IPv4, ktore nie sa przykladowe. Sprawdz recznie:" -ForegroundColor Yellow
    $ips | ForEach-Object { Write-Host "  $_" -ForegroundColor Yellow }
}

$zip = "$OutDir.zip"
Compress-Archive -Path (Join-Path $OutDir "*") -DestinationPath $zip -Force
Write-Host ""
Write-Host "Gotowe: $OutDir oraz $zip. Przejrzyj pliki recznie przed dodaniem do repo."
