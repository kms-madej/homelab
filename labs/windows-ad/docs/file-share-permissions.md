# Udział plikowy i uprawnienia NTFS

## Układ

| Element | Wartość |
|-|-|
| Folder główny | `F:\Dane`, udostępniony jako `Dane` |
| Podfoldery | `IT`, `Ksiegowosc`, `Sprzedaz`, `Wspolny` |
| Uprawnienia udziału | `Authenticated Users`: Full Control |
| NTFS | grupy `DL_Dane_*` (Modify na swoim folderze), `SYSTEM` i `Administrators` (Full) |
| Korzeń | `DL_Dane_Lista`: Read & Execute, „This folder only" |
| Wyliczanie | Access-Based Enumeration |

## Zasady

- Uprawnienia udziału są szerokie, a faktyczne ograniczenia stawiam przez NTFS. Obowiązuje bardziej restrykcyjne z dwóch zbiorów.
- Dziedziczenie z korzenia jest wyłączone. Przed usunięciem odziedziczonych wpisów dodaję `SYSTEM` i `Administrators`, żeby nie zablokować sobie dostępu.
- ABE ukrywa foldery bez dostępu. Żeby użytkownik w ogóle zobaczył listę w korzeniu, potrzebuje prawa odczytu na korzeniu, stąd grupa `DL_Dane_Lista`.
- Uprawnienia nadaję grupom domenowo-lokalnym (AGDLP), nie użytkownikom ani grupom globalnym.

## Weryfikacja

```powershell
Get-SmbShare Dane | Format-List *
Get-SmbShareAccess Dane
icacls F:\Dane
icacls F:\Dane\IT
```

W GUI: Properties → Security → Advanced → **Effective Access** (wybór użytkownika i podgląd efektywnych uprawnień). Test z klienta: użytkownik z `Ksiegowosc` widzi `Ksiegowosc` i `Wspolny`, ale nie `IT`.

## Break & fix

- BF-12: odebrane NTFS grupie `DL_Dane_IT`.
- BF-13: różne uprawnienia na udziale i NTFS (obowiązuje węższe).
- BF-14: przywrócone `Authenticated Users` na `F:\Dane` (wszyscy widzą wszystko).
- BF-15: pełny dysk `F:` (zapis przestaje działać).

## Jak odtworzyć

Runbook, sekcja 7. Skrypt: `New-DeptFolders.ps1`.
