<#
.SYNOPSIS
Tworzy użytkowników labu z pliku CSV i dodaje ich do grup GG_*.

.DESCRIPTION
Odpowiada sekcji 6 runbooka. Format CSV: patrz users.example.csv
(kolumny: GivenName, Surname, SamAccountName, Department, Group).
Hasło początkowe pobierane jest interaktywnie, użytkownik musi je zmienić przy pierwszym logowaniu.
W repozytorium trzymaj wyłącznie users.example.csv z fikcyjnymi danymi. Prawdziwy plik CSV jest w .gitignore.

.PARAMETER CsvPath
Ścieżka do pliku CSV.

.PARAMETER RootOu
Główne OU (domyślnie Firma). Użytkownicy trafiają do OU=<Department>,OU=Uzytkownicy,OU=<RootOu>.

.PARAMETER UpnSuffix
Sufiks UPN, domyślnie nazwa DNS domeny.

.EXAMPLE
.\New-LabUsers.ps1 -CsvPath .\users.example.csv -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateScript({ Test-Path $_ })][string]$CsvPath,
    [string]$RootOu = "Firma",
    [string]$UpnSuffix = (Get-ADDomain).DNSRoot
)

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

$domainDn = (Get-ADDomain).DistinguishedName
$password = Read-Host "Hasło początkowe dla nowych kont" -AsSecureString

foreach ($u in Import-Csv -Path $CsvPath) {
    $sam = $u.SamAccountName
    if (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) {
        Write-Host "Użytkownik istnieje: $sam"
        continue
    }
    $path = "OU=$($u.Department),OU=Uzytkownicy,OU=$RootOu,$domainDn"
    if ($PSCmdlet.ShouldProcess($sam, "Utworzenie konta w $path")) {
        New-ADUser -Name "$($u.GivenName) $($u.Surname)" `
            -GivenName $u.GivenName -Surname $u.Surname `
            -SamAccountName $sam -UserPrincipalName "$sam@$UpnSuffix" `
            -Department $u.Department -Path $path `
            -AccountPassword $password -ChangePasswordAtLogon $true -Enabled $true
        Add-ADGroupMember -Identity $u.Group -Members $sam
        Write-Host "Utworzono: $sam -> $($u.Group)"
    }
}
