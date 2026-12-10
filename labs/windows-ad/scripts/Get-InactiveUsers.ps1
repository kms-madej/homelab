<#
.SYNOPSIS
Raport kont użytkowników nieaktywnych od N dni (tylko odczyt).

.PARAMETER Days
Liczba dni bez logowania (domyślnie 90).

.PARAMETER OutFile
Opcjonalnie: zapis wyniku do CSV (nie dodawaj takiego pliku do repo).

.EXAMPLE
.\Get-InactiveUsers.ps1 -Days 60 | Format-Table
#>
[CmdletBinding()]
param(
    [int]$Days = 90,
    [string]$OutFile
)

Import-Module ActiveDirectory
$cutoff = (Get-Date).AddDays(-$Days)

# LastLogonDate jest replikowane z opóźnieniem (do ok. 14 dni), więc to raport poglądowy
$result = Get-ADUser -Filter { Enabled -eq $true } -Properties LastLogonDate, Department |
    Where-Object { -not $_.LastLogonDate -or $_.LastLogonDate -lt $cutoff } |
    Select-Object SamAccountName, Name, Department, LastLogonDate |
    Sort-Object LastLogonDate

if ($OutFile) { $result | Export-Csv -Path $OutFile -NoTypeInformation -Encoding UTF8 }
$result
