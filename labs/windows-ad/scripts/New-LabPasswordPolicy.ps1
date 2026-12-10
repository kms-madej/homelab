<#
.SYNOPSIS
Ustawia politykę haseł domeny (Default Domain Policy) i Fine-Grained Password Policy PSO_IT dla GG_IT.

.DESCRIPTION
Odpowiada sekcji 8 runbooka. Wartości to ustawienia laboratoryjne. W środowisku produkcyjnym dobiera się je
do wymagań organizacji (np. wytyczne NIST: długość ponad złożoność, bez wymuszonej rotacji bez podejrzenia incydentu).

.PARAMETER MinLength
Minimalna długość hasła domeny.

.PARAMETER LockoutThreshold
Liczba błędnych prób przed blokadą konta.

.EXAMPLE
.\New-LabPasswordPolicy.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [int]$MinLength = 12,
    [int]$LockoutThreshold = 5,
    [int]$PsoItMinLength = 14,
    [string]$PsoGroup = "GG_IT"
)

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

$domain = (Get-ADDomain).DNSRoot

if ($PSCmdlet.ShouldProcess($domain, "Domyślna polityka haseł i blokady")) {
    Set-ADDefaultDomainPasswordPolicy -Identity $domain `
        -MinPasswordLength $MinLength `
        -ComplexityEnabled $true `
        -PasswordHistoryCount 10 `
        -MaxPasswordAge (New-TimeSpan -Days 90) `
        -MinPasswordAge (New-TimeSpan -Days 1) `
        -LockoutThreshold $LockoutThreshold `
        -LockoutDuration (New-TimeSpan -Minutes 15) `
        -LockoutObservationWindow (New-TimeSpan -Minutes 15)
}

if (-not (Get-ADFineGrainedPasswordPolicy -Filter "Name -eq 'PSO_IT'" -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess("PSO_IT", "Utworzenie Fine-Grained Password Policy")) {
        New-ADFineGrainedPasswordPolicy -Name "PSO_IT" -Precedence 10 `
            -MinPasswordLength $PsoItMinLength -ComplexityEnabled $true `
            -PasswordHistoryCount 12 `
            -MaxPasswordAge (New-TimeSpan -Days 90) -MinPasswordAge (New-TimeSpan -Days 1) `
            -LockoutThreshold 5 `
            -LockoutDuration (New-TimeSpan -Minutes 15) -LockoutObservationWindow (New-TimeSpan -Minutes 15) `
            -ReversibleEncryptionEnabled $false
        Add-ADFineGrainedPasswordPolicySubject -Identity "PSO_IT" -Subjects $PsoGroup
    }
}
else {
    Write-Host "PSO_IT już istnieje."
}

Get-ADDefaultDomainPasswordPolicy
Get-ADFineGrainedPasswordPolicy -Filter * | Format-List Name, Precedence, MinPasswordLength, LockoutThreshold
