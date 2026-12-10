<#
.SYNOPSIS
Tworzy strukturę AD labu: OU, grupy globalne (GG_*), grupy domenowo-lokalne (DL_Dane_*) i członkostwa (AGDLP).

.DESCRIPTION
Odpowiada sekcji 6 runbooka. Skrypt jest idempotentny: istniejące obiekty pomija.
Układ OU: Firma > Uzytkownicy {IT, Ksiegowosc, Sprzedaz}, Komputery, Grupy, Serwery.
Nazwy bez polskich znaków (ASCII), żeby uniknąć problemów ze skryptami i kodowaniem.

.PARAMETER DomainDN
Distinguished Name domeny, np. DC=ad,DC=lab,DC=test. Domyślnie wykrywane z AD.

.PARAMETER RootOu
Nazwa głównego OU (domyślnie Firma).

.EXAMPLE
.\New-LabAdStructure.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$DomainDN = (Get-ADDomain).DistinguishedName,
    [string]$RootOu = "Firma"
)

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

function New-LabOu {
    param([string]$Name, [string]$Path)
    $dn = "OU=$Name,$Path"
    if (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$dn'" -ErrorAction SilentlyContinue) {
        Write-Host "OU istnieje: $dn"
    }
    elseif ($PSCmdlet.ShouldProcess($dn, "Utworzenie OU")) {
        New-ADOrganizationalUnit -Name $Name -Path $Path -ProtectedFromAccidentalDeletion $true
    }
}

function New-LabGroup {
    param([string]$Name, [string]$Scope, [string]$Path, [string]$Description)
    if (Get-ADGroup -Filter "Name -eq '$Name'" -ErrorAction SilentlyContinue) {
        Write-Host "Grupa istnieje: $Name"
    }
    elseif ($PSCmdlet.ShouldProcess($Name, "Utworzenie grupy ($Scope)")) {
        New-ADGroup -Name $Name -GroupScope $Scope -GroupCategory Security -Path $Path -Description $Description
    }
}

function Add-LabMember {
    param([string]$Group, [string]$Member)
    $already = Get-ADGroupMember -Identity $Group -ErrorAction SilentlyContinue | Where-Object { $_.SamAccountName -eq $Member }
    if ($already) { return }
    if ($PSCmdlet.ShouldProcess("$Group", "Dodanie $Member")) {
        Add-ADGroupMember -Identity $Group -Members $Member
    }
}

$rootDn = "OU=$RootOu,$DomainDN"
New-LabOu -Name $RootOu -Path $DomainDN
foreach ($ou in "Uzytkownicy", "Komputery", "Grupy", "Serwery") {
    New-LabOu -Name $ou -Path $rootDn
}
foreach ($ou in "IT", "Ksiegowosc", "Sprzedaz") {
    New-LabOu -Name $ou -Path "OU=Uzytkownicy,$rootDn"
}

$groupsDn = "OU=Grupy,$rootDn"

# grupy globalne: kto (role)
foreach ($g in "GG_IT", "GG_Ksiegowosc", "GG_Sprzedaz", "GG_Helpdesk") {
    New-LabGroup -Name $g -Scope Global -Path $groupsDn -Description "Grupa globalna: $g"
}

# grupy domenowo-lokalne: do czego (uprawnienia do zasobów)
$dl = @{
    "DL_Dane_IT"         = "Dostęp RW do folderu IT"
    "DL_Dane_Ksiegowosc" = "Dostęp RW do folderu Ksiegowosc"
    "DL_Dane_Sprzedaz"   = "Dostęp RW do folderu Sprzedaz"
    "DL_Dane_Wspolny"    = "Dostęp RW do folderu Wspolny"
    "DL_Dane_Lista"      = "Wyświetlanie zawartości katalogu głównego Dane (ABE)"
}
foreach ($name in $dl.Keys) {
    New-LabGroup -Name $name -Scope DomainLocal -Path $groupsDn -Description $dl[$name]
}

# AGDLP: konta -> GG -> DL -> uprawnienia
Add-LabMember -Group "DL_Dane_IT"         -Member "GG_IT"
Add-LabMember -Group "DL_Dane_Ksiegowosc" -Member "GG_Ksiegowosc"
Add-LabMember -Group "DL_Dane_Sprzedaz"   -Member "GG_Sprzedaz"
foreach ($g in "GG_IT", "GG_Ksiegowosc", "GG_Sprzedaz") {
    Add-LabMember -Group "DL_Dane_Wspolny" -Member $g
    Add-LabMember -Group "DL_Dane_Lista"   -Member $g
}

# przekierowanie domyślnej lokalizacji nowych komputerów i użytkowników do OU Firma
if ($PSCmdlet.ShouldProcess("redircmp", "Nowe komputery trafiają do OU Komputery")) {
    redircmp "OU=Komputery,$rootDn" | Out-Null
}

Write-Host "Gotowe. Sprawdź: Get-ADOrganizationalUnit -Filter * | Select Name,DistinguishedName"
