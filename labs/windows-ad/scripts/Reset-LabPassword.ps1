<#
.SYNOPSIS
Reset hasła użytkownika z wymuszeniem zmiany przy logowaniu (scenariusz Helpdesku).

.DESCRIPTION
Hasło tymczasowe jest pobierane interaktywnie. Konto odblokowywane jest przy okazji.
Uprawnienie do resetu na OU Sprzedaz ma GG_Helpdesk (delegacja z sekcji 6 runbooka).

.EXAMPLE
.\Reset-LabPassword.ps1 -SamAccountName pwisniewski -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$SamAccountName
)

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

$user = Get-ADUser -Identity $SamAccountName -Properties LockedOut
$new = Read-Host "Nowe hasło tymczasowe" -AsSecureString

if ($PSCmdlet.ShouldProcess($user.DistinguishedName, "Reset hasła + zmiana przy logowaniu")) {
    Set-ADAccountPassword -Identity $user -Reset -NewPassword $new
    Set-ADUser -Identity $user -ChangePasswordAtLogon $true
    if ($user.LockedOut) { Unlock-ADAccount -Identity $user }
    Write-Host "Hasło zresetowane: $SamAccountName"
}
