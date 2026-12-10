# Skrypty labu Active Directory

Skrypty PowerShell odpowiadające krokom z `windows-server-lab.md`. Każdy ma komentarz pomocy:

```powershell
Get-Help .\Install-LabDhcp.ps1 -Full
```

Domyślne wartości i przykłady używają adresów dokumentacyjnych (`192.0.2.0/24`, RFC 5737) oraz domeny `ad.lab.test` (NetBIOS `LAB`). Przed użyciem w swoim labie podaj własne wartości w parametrach.

## Skrypty

| Skrypt | Maszyna | Opis |
|-|-|-|
| `Initialize-LabServer.ps1` | DC01 | nazwa, statyczny IP, DNS, strefa czasowa, dysk danych |
| `Install-LabForest.ps1` | DC01 | rola AD DS i awans do nowego lasu |
| `Set-LabDns.ps1` | DC01 | forwarder, strefa odwrotna, DNS karty |
| `Install-LabDhcp.ps1` | DC01 | DHCP: autoryzacja, zakres, opcje, rezerwacja, opóźniony start |
| `Join-LabClient.ps1` | klient | dołączenie do domeny |
| `New-LabAdStructure.ps1` | DC01 | OU, grupy GG/DL, AGDLP |
| `New-LabUsers.ps1` | DC01 | użytkownicy z CSV (`users.example.csv`) |
| `New-DeptFolders.ps1` | DC01 | foldery, udział z ABE, NTFS |
| `New-LabPasswordPolicy.ps1` | DC01 | polityka domeny i PSO |
| `Get-InactiveUsers.ps1` | DC01 | raport nieaktywnych kont |
| `Reset-LabPassword.ps1` | DC01 | reset hasła helpdesku |
| `Get-GroupMembersReport.ps1` | DC01 | raport członków grup |
| `Set-LabRdp.ps1` | oba | włączenie/wyłączenie RDP |
| `Test-LabHealth.ps1` | oba | testy PASS/FAIL |
| `Export-LabDocs.ps1` | oba | zbiórka i anonimizacja wyników do dokumentacji |

## Zasady

- Skrypty zmieniające stan obsługują `-WhatIf`. Najpierw uruchom z tym przełącznikiem.
- Skrypty są idempotentne: istniejące obiekty pomijają.
- Hasła podawane są interaktywnie, nigdy w kodzie.
- Prawdziwe pliki z danymi (CSV z użytkownikami, wyniki eksportu) nie trafiają do repo (`.gitignore`).
- Składnia pisana pod PowerShell 5.1. Po każdym uruchomieniu w labie dopisz tu, co faktycznie przetestowałeś.

## Wymagania

- DC01: moduły `ActiveDirectory`, `DnsServer`, `DhcpServer`, `SmbShare` (instalowane z rolami i RSAT).
- Uruchamianie w PowerShellu jako administrator.
