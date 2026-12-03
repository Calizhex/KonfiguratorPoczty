import XCTest
@testable import MailConfigCore

final class MailConfigCoreTests: XCTestCase {

    private func sampleIMAP() -> AccountConfig {
        var c = AccountConfig()
        c.displayName = "Jan Kowalski"
        c.emailAddress = "jan.kowalski@firma.pl"
        c.incomingServer = "mail.firma.pl"
        c.smtpServer = "mail.firma.pl"
        return c
    }

    func testValidIMAPHasNoErrors() {
        XCTAssertFalse(AccountValidator.hasErrors(sampleIMAP()))
    }

    func testPRFContainsIMAPAccount() {
        let prf = PRFGenerator.generate(sampleIMAP())
        XCTAssertTrue(prf.contains("Account1=IMAP_I_Mail\r\n"))
        XCTAssertTrue(prf.contains("IMAPServer=mail.firma.pl\r\n"))
        XCTAssertTrue(prf.contains("IMAPUserName=jan.kowalski@firma.pl\r\n"))
        XCTAssertTrue(prf.contains("IMAPPort=993\r\n"))
        XCTAssertTrue(prf.contains("IMAPUseSSL=1\r\n"))
        XCTAssertTrue(prf.contains("SMTPPort=465\r\n"))
        XCTAssertTrue(prf.contains("SMTPSecureConnection=1\r\n"))
        XCTAssertTrue(prf.contains("SMTPAuthMethod=0\r\n"))
        XCTAssertFalse(prf.lowercased().contains("password="))
    }

    func testPRFPOP3LeaveOnServerFlags() {
        var c = sampleIMAP()
        c.incomingProtocol = .pop3
        c.incomingPort = 995
        c.popLeaveOnServer = true
        c.popRemoveAfterDays = 14
        c.popRemoveWhenDeleted = true
        // 0x1 | 0x2 | 0x4 | (14 << 16) = 0xE0007
        XCTAssertTrue(PRFGenerator.generate(c).contains("LeaveOnServer=0xE0007\r\n"))
        XCTAssertTrue(PRFGenerator.generate(c).contains("Account1=I_Mail\r\n"))
    }

    func testPRFEncodingASCIIAndUnicode() {
        var c = sampleIMAP()
        let ascii = PRFGenerator.encode(PRFGenerator.generate(c), preferred: .utf16LE)
        XCTAssertNotEqual(ascii.prefix(2), Data([0xFF, 0xFE]))
        c.displayName = "Paweł Żak"
        let unicode = PRFGenerator.encode(PRFGenerator.generate(c), preferred: .utf16LE)
        XCTAssertEqual(unicode.prefix(2), Data([0xFF, 0xFE]))
    }

    func testCMDIsASCIIWithCRLF() {
        let cmd = CMDGenerator.generate(sampleIMAP())
        XCTAssertNotNil(cmd.data(using: .ascii, allowLossyConversion: false))
        XCTAssertTrue(cmd.contains("/importprf \"%PRF%\""))
        XCTAssertTrue(cmd.contains("jan.kowalski_firma.pl.prf"))
        XCTAssertFalse(cmd.replacingOccurrences(of: "\r\n", with: "").contains("\n"))
    }

    func testFileNamesAreSanitized() {
        var c = sampleIMAP()
        c.emailAddress = "łukasz.żółć@firma.pl"
        let names = PackageFileNames(account: c)
        XCTAssertEqual(names.prf, "lukasz.zolc_firma.pl.prf")
    }

    func testSeparateSMTPUserRequired() {
        var c = sampleIMAP()
        c.smtpAuth = .separateCredentials
        XCTAssertTrue(AccountValidator.hasErrors(c))
        c.smtpUsername = "smtp-user"
        XCTAssertFalse(AccountValidator.hasErrors(c))
        XCTAssertTrue(PRFGenerator.generate(c).contains("SMTPUserName=smtp-user\r\n"))
    }
}
