# Active Directory i DNS

## Co powstaje

Nowy las i domena `ad.lab.test` (NetBIOS `LAB`) na `DC01`, z DNS zintegrowanym z AD. Awans robię kreatorem Server Managera albo skryptem `Install-LabForest.ps1` (hasło DSRM podawane interaktywnie).

## Jak to działa

- AD korzysta z DNS do lokalizowania usług. Klient pyta o rekordy SRV `_ldap._tcp.dc._msdcs.ad.lab.test` i dopiero wtedy łączy się z kontrolerem.
- Karta sieciowa DC wskazuje DNS na siebie. Zapytania spoza strefy AD DC przekazuje dalej przez forwarder na router.
- Strefa odwrotna (`0.2.0.192.in-addr.arpa`) dostarcza rekordy PTR potrzebne do diagnostyki i części usług.
- Wszystkie pięć ról FSMO leży na `DC01` (jeden kontroler).

## Decyzje

| Decyzja | Powód |
|-|-|
| Statyczny IP i nazwa przed awansem | zmiana po awansie psuje rekordy DNS i SRV |
| DNS karty na siebie po awansie | DC musi rozwiązywać własne rekordy SRV |
| Forwarder zamiast rozwiązywania od korzenia | prostota; internet z labu przez router |
| Strefa zintegrowana z AD, bezpieczne aktualizacje | replikacja razem z AD i ochrona rekordów |

## Weryfikacja

```powershell
dcdiag /test:Advertising /test:Services
nslookup -type=SRV _ldap._tcp.dc._msdcs.ad.lab.test
Get-Service NTDS, DNS, Netlogon, KDC
netdom query fsmo
```

Zbiorczo: `scripts/Test-LabHealth.ps1`.

## Typowe awarie (break & fix)

- BF-01: zatrzymana usługa DNS, więc logowanie i SRV nie działają.
- BF-02: DNS karty DC na zewnętrzny resolver, więc brak rekordów SRV i błędy `dcdiag`.
- BF-06: klient z DNS na `1.1.1.1` nie dołączy do domeny.
- BF-08: rozjechany czas klienta powoduje błędy Kerberos.

## Jak odtworzyć

Runbook, sekcja 3. Skrypty: `Install-LabForest.ps1`, `Set-LabDns.ps1`.
