# DHCP

## Konfiguracja

| Element | Wartość |
|-|-|
| Serwer | `DC01`, autoryzowany w AD |
| Zakres | `192.0.2.100` - `192.0.2.200`, maska `255.255.255.0` |
| Opcje | 003 router `192.0.2.1`, 006 DNS `192.0.2.2`, 015 sufiks `ad.lab.test` |
| Adresy statyczne | `192.0.2.1` - `192.0.2.99`, poza zakresem |
| Rezerwacja | `192.0.2.150` dla `WIN11-01` (po adresie MAC) |
| Start usługi | Automatic (Delayed Start) |

## Decyzje

- **DNS z DHCP wskazuje na DC**, bo tylko DNS domeny zawiera rekordy SRV potrzebne do dołączenia i logowania.
- **Rezerwacja zamiast adresu statycznego na kliencie**: zmiany adresu, bramy i DNS robię centralnie.
- **Opóźniony start**: po restarcie DC usługa DHCP potrafi wystartować przed AD DS (zdarzenia 1059 i 1046), uznać serwer za nieautoryzowany i przestać obsługiwać klientów.
- Format MAC w rezerwacji: 12 cyfr bez separatorów albo z myślnikami (dwukropki generują ostrzeżenie).

## Diagnostyka

```powershell
Get-Service DHCPServer
Get-DhcpServerInDC
Get-DhcpServerv4Scope
Get-DhcpServerv4Lease -ScopeId 192.0.2.0
```

Na kliencie: `ipconfig /all` (pole „DHCP Server" pokazuje, kto odpowiedział; przy rogue DHCP będzie to inny adres), `ipconfig /renew` w konsoli administratora. Klient w APIPA (`169.254.x.x`) sam ponawia próbę co kilka minut.

## Incydent: DHCP po restarcie DC (BF-20, 2026-12-10)

Po restarcie DC01 klient nie dostał adresu. W dzienniku DHCP-Server były zdarzenia 1059 i 1046; ostrzeżenie 10020 (IPv6) nie miało związku. Naprawa: `Restart-Service DHCPServer`, kontrola `Get-DhcpServerInDC`, na stałe opóźniony start. Wniosek: na kliencie utrzymuję lokalne konto administratora (break-glass), w produkcji z hasłem zarządzanym przez LAPS.

## Jak odtworzyć

Runbook, sekcja 4. Skrypt: `Install-LabDhcp.ps1` (obsługuje `-WhatIf`).
