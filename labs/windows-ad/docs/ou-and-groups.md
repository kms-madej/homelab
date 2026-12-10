# Struktura AD: OU, grupy, delegacja

## Drzewo OU

```
ad.lab.test
└── Firma
    ├── Uzytkownicy
    │   ├── IT
    │   ├── Ksiegowosc
    │   └── Sprzedaz
    ├── Komputery
    ├── Grupy
    └── Serwery
```

Nazwy są bez polskich znaków, żeby uniknąć problemów ze skryptami i kodowaniem. OU służą do porządkowania, linkowania GPO i delegowania; obiekt może być tylko w jednej OU.

## Model AGDLP

Account → Global group → Domain Local group → Permission.

| Typ | Grupy | Rola |
|-|-|-|
| Globalne (role) | `GG_IT`, `GG_Ksiegowosc`, `GG_Sprzedaz` | członkowie działów |
| Globalna | `GG_Helpdesk` | delegowane resetowanie haseł |
| Lokalne domeny (zasoby) | `DL_Dane_IT`, `DL_Dane_Ksiegowosc`, `DL_Dane_Sprzedaz`, `DL_Dane_Wspolny` | zapis do folderów |
| Lokalna domeny (zasób) | `DL_Dane_Lista` | listowanie korzenia `F:\Dane` |

Uprawnienia do zasobów nadaję wyłącznie grupom `DL_`. Zmiana dostępu to zmiana członkostwa, a nie edycja ACL na folderach.

## Delegacja

`GG_Helpdesk` może resetować hasła w OU `Sprzedaz` (kreator Delegation of Control). To zasada najmniejszych uprawnień: konto helpdesku nie jest w Domain Admins.

## Komputery

`redircmp "OU=Komputery,OU=Firma,DC=ad,DC=lab,DC=test"` kieruje nowe komputery do OU, bo domyślny kontener `Computers` nie przyjmuje GPO.

## Użytkownicy

Konta powstają ze skryptu z pliku CSV. W repo jest tylko `scripts/users.example.csv` z fikcyjnymi osobami, prawdziwe dane są w `.gitignore`. Hasło początkowe podaje się interaktywnie, a zmiana jest wymuszana przy pierwszym logowaniu.

## Weryfikacja

```powershell
Get-ADOrganizationalUnit -Filter * | Select Name, DistinguishedName
.\scripts\Get-GroupMembersReport.ps1 | Format-Table -AutoSize
```

## Break & fix

BF-09 (przeniesienie użytkownika do innej OU), BF-10 (reset hasła bez delegacji), BF-11 (nowa grupa wymaga ponownego logowania, bo token jest budowany przy logowaniu).

## Jak odtworzyć

Runbook, sekcja 6. Skrypty: `New-LabAdStructure.ps1`, `New-LabUsers.ps1`.
