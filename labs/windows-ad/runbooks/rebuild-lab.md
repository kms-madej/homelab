# Odtworzenie labu skryptami

Cel: z czystych maszyn do działającej domeny bez klikania. Skrypty są w [`../scripts/`](../scripts/), a każdy ma `-WhatIf`.

## Wymagania

- VM `DC01` (Windows Server 2025) i `WIN11-01` (Windows 11) według [`build-lab.md`](build-lab.md), sekcje 1-2 i 5.1-5.2.
- Własny plik `users.csv` (wzór: `users.example.csv`), poza repo.

## Kolejność

1. DC01: `Initialize-LabServer.ps1` (nazwa, IP, DNS, dysk `F:`), restart.
2. DC01: `Install-LabForest.ps1` (restart sam).
3. DC01: `Set-LabDns.ps1` oraz `Install-LabDhcp.ps1`.
4. WIN11-01: `Join-LabClient.ps1`, restart.
5. DC01: `New-LabAdStructure.ps1`, `New-LabUsers.ps1`, `New-DeptFolders.ps1`, `New-LabPasswordPolicy.ps1`.
6. GPO według sekcji 8 runbooka budowy (ręcznie w GPMC).
7. Kontrola: `Test-LabHealth.ps1` na obu maszynach (kod wyjścia 0 oznacza same PASS).

## Zapisz wynik

Po odtworzeniu dopisz do dziennika [`../docs/break-and-fix-log.md`](../docs/break-and-fix-log.md) lub do README labu datę, czas trwania i napotkane problemy. Ten zapis jest dowodem, że odtworzenie działa.
