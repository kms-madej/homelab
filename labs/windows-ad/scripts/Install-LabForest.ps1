<#
.SYNOPSIS
Instaluje rolę AD DS i awansuje serwer do kontrolera domeny w nowym lesie.

.DESCRIPTION
Odpowiada sekcji 3.2 runbooka (wersja skryptowa kreatora). Hasło DSRM jest pobierane interaktywnie
(Read-Host -AsSecureString), nie jest zapisywane w skrypcie. Po awansie serwer restartuje się sam.
Lokalny Administrator musi mieć ustawione hasło, inaczej awans zgłosi błąd.

.PARAMETER DomainName
Nazwa DNS lasu i domeny głównej, np. ad.lab.test.

.PARAMETER NetbiosName
Krótka nazwa domeny (do 15 znaków), np. LAB.

.EXAMPLE
.\Install-LabForest.ps1 -DomainName ad.lab.test -NetbiosName LAB -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$DomainName,
    [Parameter(Mandatory)][ValidateLength(1, 15)][string]$NetbiosName
)

$ErrorActionPreference = "Stop"

if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) {
    Write-Warning "Ten serwer jest już kontrolerem domeny. Nic do zrobienia."
    return
}

if ($PSCmdlet.ShouldProcess("AD-Domain-Services", "Instalacja roli")) {
    Install-WindowsFeature AD-Domain-Services -IncludeManagementTools | Out-Null
}

$dsrm = Read-Host "Hasło DSRM (tryb odzyskiwania usług katalogowych)" -AsSecureString

if ($PSCmdlet.ShouldProcess($DomainName, "Awans do kontrolera domeny (nowy las)")) {
    Install-ADDSForest -DomainName $DomainName `
        -DomainNetbiosName $NetbiosName `
        -InstallDns `
        -SafeModeAdministratorPassword $dsrm `
        -Force
}
