import Foundation

/// Generuje skrypt .cmd, który znajduje klasycznego Outlooka i importuje plik PRF.
/// Skrypt jest celowo w czystym ASCII (bez polskich znaków) i z końcami linii CRLF –
/// tak działa poprawnie w cmd.exe niezależnie od strony kodowej.
public enum CMDGenerator {

    public static func generate(_ c: AccountConfig, fileNames: PackageFileNames? = nil) -> String {
        let names = fileNames ?? PackageFileNames(account: c)
        let email = asciiSafe(c.trimmedEmail)
        let prf = names.prf

        let lines: [String] = [
            "@echo off",
            "setlocal EnableExtensions",
            "title Konfiguracja poczty - \(email)",
            "cd /d \"%~dp0\"",
            "",
            "echo ============================================================",
            "echo   Konfiguracja poczty w programie Outlook",
            "echo   Konto: \(email)",
            "echo ============================================================",
            "echo.",
            "",
            "set \"PRF=%~dp0\(prf)\"",
            "if not exist \"%PRF%\" goto :noprf",
            "",
            ":checkrunning",
            "tasklist /FI \"IMAGENAME eq OUTLOOK.EXE\" 2>nul | find /I \"OUTLOOK.EXE\" >nul",
            "if errorlevel 1 goto :findoutlook",
            "echo Program Outlook jest uruchomiony.",
            "echo Zamknij Outlook, a nastepnie nacisnij dowolny klawisz, aby kontynuowac...",
            "pause >nul",
            "goto :checkrunning",
            "",
            ":findoutlook",
            "set \"OUTLOOK=\"",
            "for /f \"tokens=2,*\" %%A in ('reg query \"HKLM\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\App Paths\\OUTLOOK.EXE\" /ve 2^>nul ^| find /I \"REG_\"') do set \"OUTLOOK=%%~B\"",
            "if defined OUTLOOK if exist \"%OUTLOOK%\" goto :run",
            "set \"OUTLOOK=\"",
            "for %%P in (\"%ProgramFiles%\\Microsoft Office\\root\\Office16\\OUTLOOK.EXE\" \"%ProgramFiles(x86)%\\Microsoft Office\\root\\Office16\\OUTLOOK.EXE\" \"%ProgramFiles%\\Microsoft Office\\Office16\\OUTLOOK.EXE\" \"%ProgramFiles(x86)%\\Microsoft Office\\Office16\\OUTLOOK.EXE\") do if exist \"%%~P\" set \"OUTLOOK=%%~P\"",
            "if defined OUTLOOK goto :run",
            "goto :nooutlook",
            "",
            ":run",
            "echo Uruchamiam Outlook i dodaje konto \(email) ...",
            "start \"\" \"%OUTLOOK%\" /importprf \"%PRF%\"",
            "echo.",
            "echo Gotowe. Gdy Outlook poprosi o haslo, wpisz haslo otrzymane",
            "echo w osobnej wiadomosci i zaznacz opcje Zapamietaj haslo.",
            "echo.",
            "pause",
            "exit /b 0",
            "",
            ":noprf",
            "echo Nie znaleziono pliku \(prf) obok tego skryptu.",
            "echo Najpierw wypakuj cale archiwum ZIP: kliknij je prawym przyciskiem myszy,",
            "echo wybierz Wyodrebnij wszystkie, a potem uruchom ten plik z wypakowanego folderu.",
            "echo.",
            "pause",
            "exit /b 1",
            "",
            ":nooutlook",
            "echo Nie znaleziono klasycznego programu Outlook na tym komputerze.",
            "echo Jesli uzywasz nowego Outlooka, skonfiguruj konto recznie",
            "echo wedlug instrukcji PDF - czesc B.",
            "echo.",
            "pause",
            "exit /b 2"
        ]
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    /// Usuwa znaki, które w cmd.exe mają specjalne znaczenie lub nie są ASCII.
    static func asciiSafe(_ s: String) -> String {
        let forbidden: Set<Character> = ["&", "|", "<", ">", "^", "%", "!", "(", ")", "\""]
        return String(s.singleLine.compactMap { ch -> Character? in
            guard ch.isASCII, !forbidden.contains(ch) else { return nil }
            return ch
        })
    }
}
