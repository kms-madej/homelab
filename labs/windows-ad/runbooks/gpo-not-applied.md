# Polityka grup nie działa

## Objaw

Ustawienie z GPO nie widać na kliencie, np. dysk sieciowy się nie mapuje albo blokada nie działa.

## Diagnoza

1. Na kliencie `gpupdate /force`, wylogowanie i logowanie (ustawienia użytkownika stosują się przy logowaniu).
2. `gpresult /r`: czy GPO jest na liście „Applied" czy „Denied" (i z jakiego powodu).
3. GPMC → Group Policy Results dla komputera i użytkownika, albo `gpresult /h C:\gpo.html`.
4. Czy użytkownik i komputer są w OU, do której podpięto GPO? Czy to ustawienie użytkownika podpięte do OU z komputerami (nie zadziała bez loopback)?
5. GPMC → OU → zakładka **Group Policy Inheritance**: Block Inheritance, Enforced, kolejność.
6. Security Filtering i Delegation: jeśli zawężono do grupy, `Authenticated Users` lub `Domain Computers` musi mieć **Read** (MS16-072).
7. Czy użytkownik ma świeży token: `whoami /groups` po ponownym logowaniu.

## Najczęstsze przyczyny w labie

| Objaw | Przyczyna | Naprawa |
|-|-|-|
| GPO zastosowane, dysk `I:` się nie mapuje | Item-level targeting z grupą wpisaną ręcznie, puste SID | wybierz grupę przyciskiem `…` (Check Names), opcja „User in group" |
| Po zawężeniu filtra GPO przestało działać | brak Read dla komputera | dodaj `Authenticated Users` z samym Read na zakładce Delegation |
| Zablokowany Panel sterowania blokuje też Ustawienia | `NoControlPanel` obejmuje oba | „Show only specified Control Panel items" (np. `Microsoft.DevicesAndPrinters`) |
| Polityka haseł nie dotyczy grupy | polityka domeny nie ma wyjątków | PSO (`PSO_IT`) przypisane do grupy |

## Powiązane

BF-16, BF-17, BF-18 ([`dziennik`](../docs/break-and-fix-log.md)), opis w [`gpo.md`](../docs/gpo.md).
