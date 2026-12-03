# Konfigurator Poczty (macOS → Outlook dla Windows)

Aplikacja na macOS dla administratora poczty. Wpisujesz dane konta, a aplikacja tworzy paczkę dla użytkownika:

| Plik w paczce ZIP | Do czego służy |
|---|---|
| `jan.kowalski_firma.pl.prf` | Profil klasycznego Outlooka z kontem IMAP/POP3 i SMTP (bez hasła) |
| `Konfiguruj-Outlook.cmd` | Szuka klasycznego Outlooka i uruchamia `outlook.exe /importprf` |
| `Instrukcja_jan.kowalski_firma.pl.pdf` | Część A: klasyczny Outlook (automatycznie), część B: nowy Outlook (ręcznie, z tabelą ustawień) |

Hasło **nigdy** nie trafia do paczki. Wysyłasz je osobno, a Outlook prosi o nie przy pierwszym połączeniu.

## Pobranie gotowej aplikacji (DMG)

GitHub Actions buduje aplikację automatycznie (Universal: Apple Silicon + Intel):

- **Wydania (Releases):** wersja jest zapisana w pliku `VERSION`. Gdy zmienisz numer (np. na `1.0.1`) i wyślesz zmianę na `main`, powstanie wydanie `v1.0.1` z plikiem `KonfiguratorPoczty-1.0.1.dmg`.
- **Każdy push na `main`:** plik DMG jest dostępny jako artefakt w zakładce *Actions* (otwórz przebieg, sekcja *Artifacts*).

**Pierwsze uruchomienie:** aplikacja ma tylko podpis ad-hoc (bez certyfikatu Apple Developer), więc macOS ją zablokuje. Otwórz *Ustawienia systemowe → Prywatność i ochrona*, przewiń w dół i kliknij **„Otwórz mimo to”**. Możesz też zdjąć blokadę w Terminalu:
```bash
xattr -dr com.apple.quarantine "/Applications/Konfigurator Poczty.app"
```

## Uruchomienie ze źródeł

Wymagania: macOS 14 lub nowszy, Xcode 15 lub nowszy (albo Command Line Tools ze Swift 5.9+).

**W Xcode:** File → Open… → wybierz `Package.swift` → schemat `KonfiguratorPoczty` → Run (⌘R).

**Jako aplikacja .app:**
```bash
chmod +x build-app.sh
./build-app.sh                      # albo: ./build-app.sh --universal --dmg
open "build/Konfigurator Poczty.app"
```

**Testy logiki (PRF, CMD, walidacja):** `swift test`

## Funkcje

- Pełna konfiguracja: IMAP/POP3, serwery, porty, szyfrowanie (brak / SSL/TLS / STARTTLS / auto), SPA, nazwa użytkownika, folder główny IMAP, opcje „zostaw na serwerze” dla POP3, uwierzytelnianie SMTP (te same dane / osobny login / brak), „Odpowiedz do”, organizacja.
- Tryb profilu: dopisanie konta do domyślnego profilu Outlooka albo osobny profil.
- Automatyczna zmiana portu przy zmianie protokołu lub szyfrowania (jeśli port był standardowy).
- Walidacja i ostrzeżenia, np. o nietypowych parach port/szyfrowanie albo połączeniu bez szyfrowania.
- **Szablony serwerów**: zapisujesz ustawienia klienta/domeny, a po wpisaniu adresu w tej domenie aplikacja proponuje szablon. Plik: `~/Library/Application Support/KonfiguratorPoczty/szablony.json`.
- Podgląd na żywo: PDF, PRF, CMD i treść e-maila.
- **Wyślij e-mailem**: otwiera nową wiadomość w Mailu z adresatem, tematem, treścią i załączonym ZIP-em.
- **Ustawienia (⌘,)**: dane administratora (stopka PDF i podpis), kodowanie PRF.

## Struktura

```
Sources/MailConfigCore/      – logika bez UI (Foundation): model, walidacja, PRF, CMD, treść instrukcji
Sources/KonfiguratorPoczty/  – aplikacja SwiftUI: formularz, podgląd, eksport ZIP/PDF, Mail
Tests/MailConfigCoreTests/   – testy jednostkowe
```

## Przed pierwszym wdrożeniem – przetestuj na Windows

Format PRF pochodzi z szablonu Office Customization Tool. Kilka rzeczy trzeba jednak sprawdzić na prawdziwym komputerze z klasycznym Outlookiem (Microsoft 365 / 2021 / 2024):

1. **IMAP + SSL/TLS (993/465)** – podstawowy scenariusz.
2. **STARTTLS (143/587)** – w PRF zapisywane jako wartość `2`. Po imporcie sprawdź w ustawieniach konta, czy Outlook pokazuje STARTTLS.
3. **Polskie znaki w nazwie wyświetlanej** – domyślnie plik zapisywany jest jako UTF-16 LE z BOM. Jeśli litery będą przekłamane, w Ustawieniach przełącz kodowanie na ANSI (Windows-1250).
4. **Dopisanie do istniejącego profilu**: uruchom paczkę na komputerze, który ma już skonfigurowane konto.
5. **POP3** – sprawdź, gdzie Outlook utworzył plik danych (.pst).
6. **SmartScreen** – plik `.cmd` z pobranego ZIP-a wywoła ostrzeżenie „System Windows ochronił ten komputer”. Instrukcja PDF opisuje, co kliknąć.

## Ograniczenia

- Działa tylko z **klasycznym** Outlookiem. Nowy Outlook dla Windows nie importuje plików konfiguracyjnych, dlatego w instrukcji PDF jest część B z ręczną konfiguracją.
- Hasła nie da się dołączyć do PRF. Outlook szyfruje je kluczem konkretnego użytkownika Windows (DPAPI).
