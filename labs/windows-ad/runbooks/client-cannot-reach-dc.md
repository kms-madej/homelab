# Klient nie łączy się z kontrolerem domeny

## Objaw

Logowanie domenowe kończy się błędem, dołączenie do domeny zgłasza „domain controller could not be contacted", albo pojawia się komunikat o utracie relacji zaufania.

## Diagnoza (od najniższej warstwy)

Diagram: [`debug-ladder`](../docs/diagrams/debug-ladder.mmd).

1. `ipconfig /all`: adres z puli, a nie `169.254.x.x`; DNS wskazuje na DC; pole „DHCP Server" to DC (inny adres sugeruje rogue DHCP).
2. `nslookup ad.lab.test` i `nslookup -type=SRV _ldap._tcp.dc._msdcs.ad.lab.test`.
3. `w32tm /query /status`: czas zgodny z DC (rozjazd powoduje błędy Kerberos), naprawa `w32tm /resync`.
4. `Test-ComputerSecureChannel -Verbose`.
5. `nltest /dsgetdc:ad.lab.test`.
6. Na DC: `Test-LabHealth.ps1`, `dcdiag`.

## Naprawa

| Przyczyna | Naprawa |
|-|-|
| DNS klienta poza DC | popraw DNS (opcja 006 DHCP lub karta sieciowa) |
| Usługa DNS na DC zatrzymana | `Start-Service DNS` |
| Obiekt komputera usunięty lub sekret rozjechany | `Test-ComputerSecureChannel -Repair -Credential <konto admina>` albo ponowne dołączenie do domeny |
| Rozjechany czas | `w32tm /resync` |

## Gdy nie ma lokalnego administratora

Zalogowanie kontem domenowym działa z pamięci podręcznej, ale zmian sieciowych bez uprawnień administratora nie zrobisz. Pomaga restart lub odczekanie ok. 5 minut, aż klient ponowi DHCP. Dlatego w labie zostawiam lokalne konto administratora (break-glass), a w produkcji zarządza nim LAPS.

## Powiązane ćwiczenia

BF-01, BF-02, BF-06, BF-07, BF-08 ([`dziennik`](../docs/break-and-fix-log.md)).
