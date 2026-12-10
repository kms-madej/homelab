# Break & fix: plan i dziennik

Raz w tygodniu psuję usługę w labie, diagnozuję i zapisuję trzy rzeczy: objaw, przyczynę, naprawę. Przed ćwiczeniem robię snapshot, po nim naprawiam ręcznie (nie rollbackiem), a dopiero potem wpisuję wynik do dziennika.

Opis kolumny „Zrobione": data wykonania ćwiczenia. Puste pole oznacza ćwiczenie jeszcze niewykonane.

## Plan ćwiczeń

| ID | Sekcja | Psuję | Spodziewany objaw | Jak diagnozuję | Zrobione |
|-|-|-|-|-|-|
| BF-01 | 3 | Zatrzymuję usługę DNS Server na DC01 (`Stop-Service DNS`) | logowanie, `nslookup`, rekordy SRV nie działają | `nslookup`, `Get-Service DNS`, Event Viewer → DNS Server | |
| BF-02 | 3 | Ustawiam DNS karty DC01 na zewnętrzny resolver | brak rekordów SRV, błędy `dcdiag` | `dcdiag`, `nslookup -type=SRV _ldap._tcp.dc._msdcs.ad.lab.test` | |
| BF-03 | 4 | Zatrzymuję usługę DHCP (`Stop-Service DHCPServer`) | klient dostaje `169.254.x.x` | `ipconfig /all` na kliencie, `Get-Service DHCPServer` | |
| BF-04 | 4 | Włączam drugi serwer DHCP (OpenWRT, interfejs `Test`) | zły adres, brama lub DNS | `ipconfig /all`: pole „DHCP Server" | |
| BF-05 | 4 | Rezerwacja z błędnym MAC | klient dostaje adres z puli, nie zarezerwowany | `Get-DhcpServerv4Lease`, lista rezerwacji | |
| BF-06 | 5 | DNS klienta na `1.1.1.1` przy dołączaniu | błąd „domain controller could not be contacted" | `nslookup`, SRV, `ipconfig /all` | |
| BF-07 | 5 | Kasuję obiekt `WIN11-01` w ADUC | błąd relacji zaufania przy logowaniu | `Test-ComputerSecureChannel` | |
| BF-08 | 5 | Rozjeżdżam czas klienta względem DC | błędy Kerberos przy logowaniu | `w32tm /query /status`, `w32tm /resync` | |
| BF-09 | 6 | Przenoszę użytkownika do innej OU | zmieniają się GPO i delegacje | `gpresult /r`, DN użytkownika | |
| BF-10 | 6 | `GG_Helpdesk` resetuje hasło w OU bez delegacji | odmowa dostępu | zakładka Security OU, kreator delegacji | |
| BF-11 | 6 | Dodaję użytkownika do grupy bez ponownego logowania | brak nowego dostępu do czasu relogowania | `whoami /groups` przed i po relogowaniu | |
| BF-12 | 7 | Odbieram NTFS grupie `DL_Dane_IT` | użytkownik IT nie ma dostępu do folderu | Effective Access, `icacls`, `whoami /groups` | |
| BF-13 | 7 | Share `Read`, NTFS `Modify` (i odwrotnie) | efektywnie obowiązuje węższe uprawnienie | `Get-SmbShareAccess`, `icacls` | |
| BF-14 | 7 | Przywracam `Authenticated Users` na `F:\Dane` | wszyscy widzą wszystkie foldery | Effective Access, `icacls` | |
| BF-15 | 7 | Wypełniam dysk `F:` (`fsutil file createnew F:\big.bin <bajty>`) | zapis na udziale nie działa | `Get-Volume`, FSRM | |
| BF-16 | 8 | Linkuję GPO do złej OU albo zawężam Security Filtering | mapowanie dysków lub polityka nie działa | `gpresult /r`, GPMC → Results | |
| BF-17 | 8 | Włączam Block Inheritance na OU | polityki z wyższego poziomu nie docierają | GPMC → Group Policy Inheritance | |
| BF-18 | 8 | 5 błędnych haseł (blokada konta) | konto zablokowane | `Get-ADUser -Properties LockedOut`, `Unlock-ADAccount` | |
| BF-19 | 9 | Odbieram uprawnienie Print grupie `GG_Sprzedaz` | drukarka nie działa lub nie pojawia się | Print Management → Security, `gpresult` | |
| BF-20 | 4 | Restartuję DC01 przy usłudze DHCP ze startem „Automatic” (bez opóźnienia) | klient po restarcie ma `169.254.x.x`, DHCP nie wydaje adresów | Event Viewer → DHCP-Server (1059, 1046), `Get-DhcpServerInDC`, `Get-Service DHCPServer` | 2026-12-10 |

## Dziennik

| Data | ID | Objaw | Przyczyna | Naprawa |
|-|-|-|-|-|
| 2026-12-05 | poza planem | Ping bramy z VLAN-u labu: „host unreachable", RX 0 na `eth1.<VLAN_TAG>` w OpenWRT | Port VM OpenWRT w bridge'u miał tylko VLAN 1, bo VM była podłączona przed włączeniem VLAN-aware | Stop/start VM OpenWRT, kontrola `bridge -c vlan show` (port ma `2-4094`) |
| 2026-12-05 | poza planem | Ping routera z VLAN-u labu nie odpowiadał | Strefa `test` miała Input `reject` | Input `accept` w strefie `test` |
| 2026-12-05 | poza planem | Ping do Proxmoxa z labu: „host unreachable" | Brak forwardu `test → lan` | Zachowanie zamierzone (segmentacja), bez zmian |
| 2026-12-07 | BF-16 (wariant) | Dysk `I:` nie mapuje się użytkownikowi z `GG_IT`, mimo że GPO `U-Mapowanie-dyskow` jest zastosowane (`gpresult /r`) i uprawnienia do folderu działają | Item-level targeting: grupa `LAB\GG_IT` wpisana ręcznie, pole SID puste, więc warunek nie jest rozpoznawany | Wybór grupy przyciskiem `…` (Select Group, Check Names): SID się wypełnia. Po `gpupdate /force` i ponownym logowaniu dysk się pojawia |
| 2026-12-10 | BF-20 | Po restarcie DC01 klient nie dostaje adresu (APIPA `169.254.x.x`), brak połączenia z DC. W Event Viewer (DHCP-Server) zdarzenia 1059 i 1046. Zdarzenie 10020 (IPv6) bez związku | Usługa DHCP wystartowała przed AD DS, nie widziała katalogu i uznała serwer za nieautoryzowany, więc przestała obsługiwać klientów | Kontrola `Get-Service DHCPServer` i `Get-DhcpServerInDC`, `Restart-Service DHCPServer`, na stałe `sc.exe config DHCPServer start= delayed-auto`. Klient sam odzyskał adres po ponowieniu DHCP (do ok. 5 min) albo po `ipconfig /renew` z konsoli administratora. Wniosek: na kliencie trzymam lokalne konto administratora (break-glass), w produkcji z hasłem w LAPS |
| | | | | |
