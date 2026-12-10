# Serwer wydruku

## Układ

- Rola **Print Server** na `DC01` (w produkcji serwer wydruku stawia się osobno).
- Drukarka wirtualna `Drukarka-Lab` ze sterownikiem „Generic / Text Only", udostępniona jako `DrukarkaLab` i opublikowana w AD.
- Uprawnienia: `GG_Sprzedaz` i `GG_Ksiegowosc` mają Print, `GG_IT` ma Manage this printer.
- Wdrożenie na klientach przez GPO (Preferences → Printers, z Item-level targeting po grupie albo Deploy with Group Policy).

## Pojęcia

- **Udostępnienie** tworzy udział `\\serwer\drukarka`, do którego można się połączyć.
- **Publikowanie** dodaje obiekt do AD, żeby drukarkę dało się znaleźć wyszukiwaniem. Nie instaluje jej na kliencie.
- Sterownik jest przechowywany na serwerze wydruku i klient pobiera go przy pierwszym połączeniu (Point and Print), więc musi pasować do architektury klienta (x64).

## Weryfikacja

Na kliencie po `gpupdate /force` i ponownym logowaniu: Ustawienia → Bluetooth i urządzenia → Drukarki i skanery. Użytkownik z `Sprzedaz` widzi `Drukarka-Lab`, użytkownik z innego działu nie. Na DC01: Print Management → kolejka wydruku.

## Break & fix

BF-19: odebranie uprawnienia Print grupie `GG_Sprzedaz`.

## Jak odtworzyć

Runbook, sekcja 9.
