import Foundation
import Testing

@testable import Shared

@Test func appLocatorFindsSiblingAppBundle() throws {
  let root = FileManager.default.temporaryDirectory
    .appendingPathComponent(UUID().uuidString, isDirectory: true)
  let binDir = root.appendingPathComponent("bin", isDirectory: true)
  let appDir = binDir.appendingPathComponent(AppPaths.appBundleName, isDirectory: true)

  try FileManager.default.createDirectory(at: appDir, withIntermediateDirectories: true)

  let resolved = AppLocator.appURL(
    executableURL: binDir.appendingPathComponent("icli"),
    environment: [:]
  )

  #expect(resolved?.path == appDir.path)
}

@Test func appLocatorFindsContainingAppBundle() throws {
  let root = FileManager.default.temporaryDirectory
    .appendingPathComponent(UUID().uuidString, isDirectory: true)
  let appDir = root.appendingPathComponent(AppPaths.appBundleName, isDirectory: true)
  let binDir =
    appDir
    .appendingPathComponent("Contents", isDirectory: true)
    .appendingPathComponent("Resources", isDirectory: true)
    .appendingPathComponent("bin", isDirectory: true)
  let executable = binDir.appendingPathComponent("icli")

  try FileManager.default.createDirectory(at: binDir, withIntermediateDirectories: true)
  FileManager.default.createFile(atPath: executable.path, contents: Data())

  let resolved = AppLocator.appURL(
    executableURL: executable,
    environment: [:]
  )

  #expect(resolved?.path == appDir.path)
}

@Test func appLocatorHonorsEnvironmentOverride() throws {
  let override = "/Applications/iCLI-dev.app"

  let resolved = AppLocator.appURL(
    executableURL: URL(fileURLWithPath: "/tmp/icli"),
    environment: ["ICLI_APP": override]
  )

  #expect(resolved?.path == override)
}

@Test func jsonValueRoundTripsAuthRequestArgs() throws {
  let args = AuthRequestArgs(reminders: true, calendars: false)
  let value = try JSONValue.encode(args)
  let decoded = try value.decode(AuthRequestArgs.self)
  #expect(decoded == args)
}

// MARK: - Contacts

@Test func authRequestArgsDecodeWithoutContactsKey() throws {
  let json = #"{"reminders":true,"calendars":false}"#
  let decoded = try AppCodec.makeDecoder().decode(AuthRequestArgs.self, from: Data(json.utf8))
  #expect(decoded == AuthRequestArgs(reminders: true, calendars: false, contacts: false))
}

@Test func authStatusPayloadDecodesWithoutContactsKey() throws {
  let json = #"{"reminders":"authorized","calendars":"denied"}"#
  let decoded = try AppCodec.makeDecoder().decode(AuthStatusPayload.self, from: Data(json.utf8))
  #expect(decoded.contacts == .unknown)
  #expect(decoded.calendars == .denied)
}

@Test(arguments: [
  ("1990-05-14", "1990-05-14"),
  ("05-14", "--05-14"),
  ("--5-4", "--05-04")
])
func contactBirthdayParsesAndFormats(input: String, expected: String) throws {
  let birthday = try #require(ContactBirthday(string: input))
  #expect(birthday.description == expected)
}

@Test(arguments: ["", "1990-13-01", "05-32", "90-05-14", "May 14", "1990-05-14-01"])
func contactBirthdayRejectsInvalidInput(input: String) {
  #expect(ContactBirthday(string: input) == nil)
}

@Test func contactLabelParsesKnownPrefixOnly() {
  #expect(ContactLabel.parse("work:jane@acme.com") == .init(label: "work", value: "jane@acme.com"))
  #expect(ContactLabel.parse("Mobile: +46 70 123") == .init(label: "mobile", value: "+46 70 123"))
  #expect(ContactLabel.parse("https://acme.com") == .init(label: nil, value: "https://acme.com"))
  #expect(ContactLabel.parse("jane@acme.com") == .init(label: nil, value: "jane@acme.com"))
}

@Test(arguments: [
  ("jane@acme.com", ContactSearchField.email),
  ("+1 (555) 010-0000", .phone),
  ("0701234567", .phone),
  ("Jane Doe", .name),
  ("R2-D2", .name),
  ("12", .name)
])
func contactSearchFieldInference(query: String, expected: ContactSearchField) {
  #expect(ContactSearchField.infer(from: query) == expected)
}

@Test(arguments: [
  ("+1 (555) 010-0000", "15550100000"),
  ("(555) 010-0000", "+15550100000"),
  ("070 123 45 67", "+46 70 123 45 67"),
  ("0046 70 123 45 67", "+46701234567"),
  ("555", "555")
])
func contactMatchingTreatsPhonesAsSame(lhs: String, rhs: String) {
  #expect(ContactMatching.samePhone(lhs, rhs))
  #expect(ContactMatching.samePhone(rhs, lhs))
}

@Test(arguments: [
  ("555", "556"),
  ("", ""),
  ("000", "0"),
  ("0100000", "15550100000"),
  ("555 010 0000", "+1234 555 010 0000"),
  ("+1 555 010 0000", "+44 555 010 0000")
])
func contactMatchingTreatsPhonesAsDifferent(lhs: String, rhs: String) {
  #expect(!ContactMatching.samePhone(lhs, rhs))
}

@Test func contactMatchingIgnoresEmailCaseAndSpaces() {
  #expect(ContactMatching.sameEmail("Jane@Acme.com", "jane@acme.com "))
}

@Test func contactMatchingSplitsFullName() {
  #expect(ContactMatching.splitName("Jane") == ("Jane", nil))
  #expect(ContactMatching.splitName(" Jane  van Doe ") == ("Jane", "van Doe"))
  #expect(ContactMatching.splitName("") == (nil, nil))
}

@Test func contactUpdateIsEmptyOnlyWithoutChanges() {
  #expect(ContactUpdate().isEmpty)
  #expect(!ContactUpdate(organizationName: "").isEmpty)
  #expect(!ContactUpdate(removeEmails: ["a@b.c"]).isEmpty)
}
