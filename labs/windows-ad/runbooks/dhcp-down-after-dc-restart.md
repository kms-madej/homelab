# DHCP nie obsługuje klientów po restarcie DC

## Objaw

Po restarcie `DC01` klienci mają adresy `169.254.x.x`. W Event Viewer (DHCP-Server) zdarzenia 1059 i 1046. Ostrzeżenie 10020 (IPv6) nie jest przyczyną.

## Przyczyna

Usługa DHCP wystartowała przed AD DS, nie widziała katalogu, uznała serwer za nieautoryzowany i przestała obsługiwać klientów.

## Naprawa

```powershell
Get-Service DHCPServer
Get-DhcpServerInDC                      # DC01 ma być na liście
Restart-Service DHCPServer
sc.exe config DHCPServer start= delayed-auto   # na stałe: start opóźniony
```

GUI: `services.msc` → DHCP Server → Properties → Startup type: Automatic (Delayed Start).

Klienci odzyskują adres sami po ponowieniu DHCP (do ok. 5 minut) albo po `ipconfig /renew` w konsoli administratora.

## Weryfikacja

`Test-LabHealth.ps1` na DC01 (sprawdza usługę, autoryzację, tryb startu i aktywny zakres). Skrypt `Install-LabDhcp.ps1` ustawia opóźniony start od razu.

## Powiązane

BF-20 w [`dzienniku`](../docs/break-and-fix-log.md), opis w [`dhcp.md`](../docs/dhcp.md).
