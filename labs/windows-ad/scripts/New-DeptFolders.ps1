<#
.SYNOPSIS
Tworzy foldery działów na dysku danych, udział SMB "Dane" (ABE) i uprawnienia NTFS (AGDLP).

.DESCRIPTION
Odpowiada sekcji 7 runbooka.
Udział: Authenticated Users = Full na poziomie udziału, faktyczną kontrolę robi NTFS
(obowiązuje bardziej restrykcyjne z uprawnień udziału i NTFS).
NTFS: dziedziczenie z korzenia wyłączone, SYSTEM i Administrators mają Full, grupy DL_Dane_* mają Modify
na swoim folderze, a DL_Dane_Lista ma tylko RX na korzeniu "tylko ten folder" (wymagane przez ABE).

.PARAMETER Root
Katalog główny danych, domyślnie F:\Dane.

.PARAMETER ShareName
Nazwa udziału, domyślnie Dane.

.EXAMPLE
.\New-DeptFolders.ps1 -Root F:\Dane -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Root = "F:\Dane",
    [string]$ShareName = "Dane",
    [string]$NetbiosName = (Get-ADDomain).NetBIOSName
)

$ErrorActionPreference = "Stop"

$folders = @{
    "IT"         = "DL_Dane_IT"
    "Ksiegowosc" = "DL_Dane_Ksiegowosc"
    "Sprzedaz"   = "DL_Dane_Sprzedaz"
    "Wspolny"    = "DL_Dane_Wspolny"
}

foreach ($f in @($Root) + ($folders.Keys | ForEach-Object { Join-Path $Root $_ })) {
    if (-not (Test-Path $f) -and $PSCmdlet.ShouldProcess($f, "Utworzenie folderu")) {
        New-Item -ItemType Directory -Path $f | Out-Null
    }
}

# udział SMB z Access-Based Enumeration
if (-not (Get-SmbShare -Name $ShareName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($ShareName, "Utworzenie udziału (ABE, Authenticated Users Full)")) {
        New-SmbShare -Name $ShareName -Path $Root -FolderEnumerationMode AccessBased -FullAccess "NT AUTHORITY\Authenticated Users" | Out-Null
    }
}
else {
    Write-Host "Udział $ShareName istnieje."
}

# NTFS korzeń: bez dziedziczenia, SYSTEM + Administrators Full, DL_Dane_Lista tylko RX na tym folderze
if ($PSCmdlet.ShouldProcess($Root, "NTFS korzenia")) {
    icacls $Root /inheritance:r | Out-Null
    icacls $Root /grant "SYSTEM:(OI)(CI)F" "BUILTIN\Administrators:(OI)(CI)F" | Out-Null
    icacls $Root /grant "${NetbiosName}\DL_Dane_Lista:(RX)" | Out-Null
}

# NTFS folderów działów
foreach ($name in $folders.Keys) {
    $path = Join-Path $Root $name
    $group = $folders[$name]
    if ($PSCmdlet.ShouldProcess($path, "NTFS: $group Modify")) {
        icacls $path /inheritance:r | Out-Null
        icacls $path /grant "SYSTEM:(OI)(CI)F" "BUILTIN\Administrators:(OI)(CI)F" | Out-Null
        icacls $path /grant "${NetbiosName}\${group}:(OI)(CI)M" | Out-Null
    }
}

Write-Host "Gotowe. Sprawdź: icacls $Root ; Get-SmbShare $ShareName | fl *"
