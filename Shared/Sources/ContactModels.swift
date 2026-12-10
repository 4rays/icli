import Foundation

/// A labeled contact value, such as an email address, phone number, URL, or postal address.
/// `label` is a canonical key (see `ContactLabel`) or the localized text of a custom label.
public struct ContactLabeledValue: Codable, Sendable, Equatable {
  public let label: String?
  public let value: String

  public init(label: String?, value: String) {
    self.label = label
    self.value = value
  }
}

/// A birthday with an optional year. Encodes as `YYYY-MM-DD`, or `--MM-DD` without a year.
public struct ContactBirthday: Codable, Sendable, Equatable, CustomStringConvertible {
  public let year: Int?
  public let month: Int
  public let day: Int

  public init?(year: Int?, month: Int, day: Int) {
    guard (1...12).contains(month), (1...31).contains(day) else { return nil }
    if let year, !(1...9999).contains(year) { return nil }
    self.year = year
    self.month = month
    self.day = day
  }

  /// Parses `YYYY-MM-DD`, `MM-DD`, or `--MM-DD`.
  public init?(string: String) {
    var raw = string.trimmingCharacters(in: .whitespaces)
    if raw.hasPrefix("--") { raw.removeFirst(2) }
    let parts = raw.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
    let numbers = parts.compactMap(Int.init)
    guard numbers.count == parts.count else { return nil }

    switch numbers.count {
    case 3:
      guard parts[0].count == 4 else { return nil }
      self.init(year: numbers[0], month: numbers[1], day: numbers[2])

    case 2:
      self.init(year: nil, month: numbers[0], day: numbers[1])

    default:
      return nil
    }
  }

  public var description: String {
    let monthDay = String(format: "%02d-%02d", month, day)
    if let year { return String(format: "%04d-", year) + monthDay }
    return "--" + monthDay
  }
}

public struct ContactItem: Identifiable, Codable, Sendable, Equatable {
  public let id: String
  public let displayName: String
  public let givenName: String
  public let middleName: String
  public let familyName: String
  public let nickname: String
  public let organizationName: String
  public let departmentName: String
  public let jobTitle: String
  public let emails: [ContactLabeledValue]
  public let phones: [ContactLabeledValue]
  public let urls: [ContactLabeledValue]
  public let postalAddresses: [ContactLabeledValue]
  public let birthday: ContactBirthday?

  public init(
    id: String,
    displayName: String,
    givenName: String,
    middleName: String,
    familyName: String,
    nickname: String,
    organizationName: String,
    departmentName: String,
    jobTitle: String,
    emails: [ContactLabeledValue],
    phones: [ContactLabeledValue],
    urls: [ContactLabeledValue],
    postalAddresses: [ContactLabeledValue],
    birthday: ContactBirthday?
  ) {
    self.id = id
    self.displayName = displayName
    self.givenName = givenName
    self.middleName = middleName
    self.familyName = familyName
    self.nickname = nickname
    self.organizationName = organizationName
    self.departmentName = departmentName
    self.jobTitle = jobTitle
    self.emails = emails
    self.phones = phones
    self.urls = urls
    self.postalAddresses = postalAddresses
    self.birthday = birthday
  }
}

public struct ContactGroup: Identifiable, Codable, Sendable, Equatable {
  public let id: String
  public let name: String
  public let memberCount: Int

  public init(id: String, name: String, memberCount: Int) {
    self.id = id
    self.name = name
    self.memberCount = memberCount
  }
}

public struct ContactDraft: Codable, Sendable, Equatable {
  public var givenName: String?
  public var familyName: String?
  public var nickname: String?
  public var organizationName: String?
  public var jobTitle: String?
  public var emails: [ContactLabeledValue]
  public var phones: [ContactLabeledValue]
  public var urls: [ContactLabeledValue]
  public var birthday: ContactBirthday?

  public init(
    givenName: String? = nil,
    familyName: String? = nil,
    nickname: String? = nil,
    organizationName: String? = nil,
    jobTitle: String? = nil,
    emails: [ContactLabeledValue] = [],
    phones: [ContactLabeledValue] = [],
    urls: [ContactLabeledValue] = [],
    birthday: ContactBirthday? = nil
  ) {
    self.givenName = givenName
    self.familyName = familyName
    self.nickname = nickname
    self.organizationName = organizationName
    self.jobTitle = jobTitle
    self.emails = emails
    self.phones = phones
    self.urls = urls
    self.birthday = birthday
  }

  /// A contact needs a person name or an organization name.
  public var hasIdentity: Bool {
    [givenName, familyName, organizationName].contains { !($0 ?? "").isEmpty }
  }
}

/// A partial change to a contact. A nil scalar keeps the current value; an empty string clears it.
public struct ContactUpdate: Codable, Sendable, Equatable {
  public var givenName: String?
  public var familyName: String?
  public var nickname: String?
  public var organizationName: String?
  public var jobTitle: String?
  public var birthday: ContactBirthday?
  public var clearBirthday: Bool
  public var addEmails: [ContactLabeledValue]
  public var removeEmails: [String]
  public var addPhones: [ContactLabeledValue]
  public var removePhones: [String]
  public var addURLs: [ContactLabeledValue]
  public var removeURLs: [String]

  public init(
    givenName: String? = nil,
    familyName: String? = nil,
    nickname: String? = nil,
    organizationName: String? = nil,
    jobTitle: String? = nil,
    birthday: ContactBirthday? = nil,
    clearBirthday: Bool = false,
    addEmails: [ContactLabeledValue] = [],
    removeEmails: [String] = [],
    addPhones: [ContactLabeledValue] = [],
    removePhones: [String] = [],
    addURLs: [ContactLabeledValue] = [],
    removeURLs: [String] = []
  ) {
    self.givenName = givenName
    self.familyName = familyName
    self.nickname = nickname
    self.organizationName = organizationName
    self.jobTitle = jobTitle
    self.birthday = birthday
    self.clearBirthday = clearBirthday
    self.addEmails = addEmails
    self.removeEmails = removeEmails
    self.addPhones = addPhones
    self.removePhones = removePhones
    self.addURLs = addURLs
    self.removeURLs = removeURLs
  }

  public var isEmpty: Bool {
    self == ContactUpdate()
  }
}

public enum ContactSearchField: String, Codable, Sendable, Equatable, CaseIterable {
  case name, email, phone

  /// Infers the field from the query: an `@` means email; only digits and phone
  /// punctuation (with at least three digits) means phone; anything else is a name.
  public static func infer(from query: String) -> ContactSearchField {
    if query.contains("@") { return .email }
    let phoneCharacters = CharacterSet(charactersIn: "0123456789+-() .")
    let digitCount = query.filter(\.isNumber).count

    if digitCount >= 3, query.unicodeScalars.allSatisfy(phoneCharacters.contains) {
      return .phone
    }

    return .name
  }
}

/// Canonical label keys used on the wire. The app maps them to `CNLabel*` constants.
public enum ContactLabel {
  public static let known: [String] = [
    "home", "work", "school", "other", "icloud",
    "mobile", "iphone", "main", "home-fax", "work-fax", "other-fax", "pager",
    "homepage"
  ]

  /// Parses `label:value` when the prefix is a known label key; otherwise the whole
  /// input is the value with no label. A URL such as `https://x` keeps its scheme.
  public static func parse(_ raw: String) -> ContactLabeledValue {
    if let colon = raw.firstIndex(of: ":") {
      let prefix = raw[..<colon].lowercased()

      if known.contains(prefix) {
        let value = raw[raw.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        return ContactLabeledValue(label: prefix, value: value)
      }
    }

    return ContactLabeledValue(label: nil, value: raw.trimmingCharacters(in: .whitespaces))
  }
}

public enum ContactMatching {
  /// Phone numbers match when their digits match, after leading zeros (a trunk `0` or an
  /// international `00`) are dropped. A number without a country code matches the same number
  /// with one: `(555) 010-0000` equals `+1 555 010 0000`, and `070 123 45 67` equals
  /// `+46 70 123 45 67`.
  public static func samePhone(_ lhs: String, _ rhs: String) -> Bool {
    let a = significantDigits(lhs)
    let b = significantDigits(rhs)
    guard !a.isEmpty, !b.isEmpty else { return false }
    if a == b { return true }

    let (short, long) = a.count < b.count ? (a, b) : (b, a)
    // A country code has one to three digits. Seven digits or more keep a short fragment
    // from matching the end of a longer number.
    return short.count >= 7 && long.count - short.count <= 3 && long.hasSuffix(short)
  }

  private static func significantDigits(_ phone: String) -> String {
    String(phone.filter(\.isNumber).drop { $0 == "0" })
  }

  public static func sameEmail(_ lhs: String, _ rhs: String) -> Bool {
    lhs.trimmingCharacters(in: .whitespaces)
      .caseInsensitiveCompare(rhs.trimmingCharacters(in: .whitespaces)) == .orderedSame
  }

  /// Splits a full name into given and family names at the first space.
  public static func splitName(_ fullName: String) -> (given: String?, family: String?) {
    let trimmed = fullName.trimmingCharacters(in: .whitespaces)
    guard !trimmed.isEmpty else { return (nil, nil) }
    guard let space = trimmed.firstIndex(of: " ") else { return (trimmed, nil) }
    let given = String(trimmed[..<space])
    let family = trimmed[trimmed.index(after: space)...].trimmingCharacters(in: .whitespaces)
    return (given, family.isEmpty ? nil : family)
  }
}
