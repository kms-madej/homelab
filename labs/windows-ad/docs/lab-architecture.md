# Architektura labu

## Cel

Lab pokazuje budowę małego środowiska domenowego od zera: kontroler domeny z DNS i DHCP, klient dołączony do domeny, struktura AD, udział plikowy z uprawnieniami, polityki grup i drukarka. Całość jest powtarzalna według runbooka i skryptów.

## Maszyny

| Maszyna | System | Rola | Zasoby |
|-|-|-|-|
| `DC01` | Windows Server 2025 | AD DS, DNS, DHCP, serwer plików i wydruku | 6 GiB RAM, dysk systemowy 40 GB, dysk danych 8 GB (`F:`) |
| `WIN11-01` | Windows 11 | klient domenowy | wg runbooka, sekcja 5 |

Konfiguracja VM: UEFI (OVMF), chipset q35, TPM 2.0, dyski i karta sieciowa VirtIO. Dysk danych jest osobny od systemu i wyłączony z backupów (`backup=0`), bo dane odtwarzam skryptami.

## Sieć

| Element | Wartość w dokumentacji |
|-|-|
| Podsieć labu | `192.0.2.0/24` (osobny VLAN, bridge Proxmoxa z obsługą VLAN) |
| Router (OpenWRT, strefa `test`) | `192.0.2.1` |
| DC01 | `192.0.2.2` (statyczny) |
| Pula DHCP | `192.0.2.100` - `192.0.2.200` |
| Rezerwacja | `192.0.2.150` dla `WIN11-01` |

Szczegóły segmentacji: strefa firewalla labu ma dostęp do internetu (forward do `wan`), a ruch do sieci zarządzającej jest zablokowany. Wejście do labu z zewnątrz (RDP do zbierania materiałów) otwieram tymczasowo wąską regułą i usuwam ją po pracy.

## Decyzje i kompromisy

| Decyzja | Powód | Koszt |
|-|-|-|
| Jedna VM łączy AD DS, DNS, DHCP, pliki, wydruk | prosty lab, mało RAM-u | w produkcji role rozdziela się (np. DC bez ról dodatkowych) |
| Jeden kontroler domeny | oszczędność zasobów | brak redundancji; drugi DC jest w planie rozszerzeń |
| Opóźniony start DHCP | DHCP startował przed AD i przestawał obsługiwać klientów (BF-20) | jedna dodatkowa konfiguracja usługi |
| Nazwy obiektów AD bez polskich znaków | prostsze skrypty i eksporty | mniej naturalne nazwy |
| Domena `ad.lab.test` | `.test` nie istnieje w publicznym DNS (RFC 2606) | w produkcji używa się subdomeny własnej domeny |
| Uprawnienia przez AGDLP | zmiana dostępu to zmiana członkostwa grup | więcej obiektów do utrzymania |

## Ograniczenia i plan poprawy

- Lab jest edukacyjny: brak kopii zapasowej AD, drugiego DC i certyfikatów (w planie: Windows Server Backup, DC02, Recycle Bin, LAPS).
- Skrypty z `scripts/` pisane pod PowerShell 5.1; ich testy w labie dopisuję do `scripts/README.md`.

## Jak odtworzyć

Runbook, sekcje 1-2, a skrypt `Initialize-LabServer.ps1` automatyzuje konfigurację bazową serwera.
