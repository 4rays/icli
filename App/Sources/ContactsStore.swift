import Contacts
import Foundation

actor ContactsStore {
  private let store = CNContactStore()

  func requestAccess() async throws {
    // A fresh store keeps the non-Sendable actor-owned store inside this actor.
    let granted = (try? await CNContactStore().requestAccess(for: .contacts)) ?? false
    guard granted else { throw ICLIError.accessDenied("Contacts") }
  }

  // MARK: - Reads

  func contacts(inGroup groupName: String?, limit: Int?) throws -> [ContactItem] {
    let request = CNContactFetchRequest(keysToFetch: Self.keysToFetch)
    request.sortOrder = .userDefault
    request.unifyResults = true

    if let groupName {
      let group = try cnGroup(named: groupName)
      request.predicate = CNContact.predicateForContactsInGroup(withIdentifier: group.identifier)
    }

    var items: [ContactItem] = []

    try store.enumerateContacts(with: request) { contact, stop in
      items.append(Self.makeItem(contact))
      if let limit, items.count >= limit { stop.pointee = true }
    }

    return items
  }

  func search(_ query: String, field: ContactSearchField) throws -> [ContactItem] {
    let trimmed = query.trimmingCharacters(in: .whitespaces)
    guard !trimmed.isEmpty else { throw ICLIError.missingArgument("query") }

    let predicate: NSPredicate

    switch field {
    case .name:
      predicate = CNContact.predicateForContacts(matchingName: trimmed)

    case .email:
      predicate = CNContact.predicateForContacts(matchingEmailAddress: trimmed)

    case .phone:
      predicate = CNContact.predicateForContacts(matching: CNPhoneNumber(stringValue: trimmed))
    }

    return try store.unifiedContacts(matching: predicate, keysToFetch: Self.keysToFetch)
      .map(Self.makeItem)
  }

  func contact(id: String) throws -> ContactItem {
    Self.makeItem(try cnContact(withID: id))
  }

  func groups() throws -> [ContactGroup] {
    try store.groups(matching: nil).map { group in
      let predicate = CNContact.predicateForContactsInGroup(withIdentifier: group.identifier)

      let members = try store.unifiedContacts(
        matching: predicate,
        keysToFetch: [CNContactIdentifierKey as CNKeyDescriptor]
      )

      return ContactGroup(id: group.identifier, name: group.name, memberCount: members.count)
    }
    .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }

  // MARK: - Writes

  func createContact(_ draft: ContactDraft, groupName: String?) throws -> ContactItem {
    guard draft.hasIdentity else {
      throw ICLIError.missingArgument("name or --org")
    }

    let group = try groupName.map(cnGroup(named:))

    let contact = CNMutableContact()
    contact.givenName = draft.givenName ?? ""
    contact.familyName = draft.familyName ?? ""
    contact.nickname = draft.nickname ?? ""
    contact.organizationName = draft.organizationName ?? ""
    contact.jobTitle = draft.jobTitle ?? ""

    if draft.givenName == nil, draft.familyName == nil, draft.organizationName != nil {
      contact.contactType = .organization
    }

    contact.emailAddresses = draft.emails.map(Self.emailValue)
    contact.phoneNumbers = draft.phones.map(Self.phoneValue)
    contact.urlAddresses = draft.urls.map(Self.urlValue)
    contact.birthday = draft.birthday.map(Self.dateComponents)

    let request = CNSaveRequest()
    request.add(contact, toContainerWithIdentifier: nil)
    if let group { request.addMember(contact, to: group) }
    try store.execute(request)

    return Self.makeItem(try cnContact(withID: contact.identifier))
  }

  func updateContact(id: String, update: ContactUpdate) throws -> ContactItem {
    guard !update.isEmpty else {
      throw ICLIError.missingArgument("at least one field to change")
    }

    guard let contact = try cnContact(withID: id).mutableCopy() as? CNMutableContact else {
      throw ICLIError.operationFailed("Cannot edit contact: \(id)")
    }

    if let value = update.givenName { contact.givenName = value }
    if let value = update.familyName { contact.familyName = value }
    if let value = update.nickname { contact.nickname = value }
    if let value = update.organizationName { contact.organizationName = value }
    if let value = update.jobTitle { contact.jobTitle = value }

    if update.clearBirthday {
      contact.birthday = nil
    } else if let birthday = update.birthday {
      contact.birthday = Self.dateComponents(birthday)
    }

    contact.emailAddresses = try Self.apply(
      current: contact.emailAddresses,
      value: { $0 as String },
      remove: update.removeEmails,
      matches: ContactMatching.sameEmail,
      kind: "Email",
      add: update.addEmails.map(Self.emailValue)
    )

    contact.phoneNumbers = try Self.apply(
      current: contact.phoneNumbers,
      value: { $0.stringValue },
      remove: update.removePhones,
      matches: ContactMatching.samePhone,
      kind: "Phone",
      add: update.addPhones.map(Self.phoneValue)
    )

    contact.urlAddresses = try Self.apply(
      current: contact.urlAddresses,
      value: { $0 as String },
      remove: update.removeURLs,
      matches: { $0 == $1 },
      kind: "URL",
      add: update.addURLs.map(Self.urlValue)
    )

    let hasIdentity = [contact.givenName, contact.familyName, contact.organizationName]
      .contains { !$0.isEmpty }

    guard hasIdentity else {
      throw ICLIError.invalidArgument("A contact needs a name or an organization.")
    }

    let request = CNSaveRequest()
    request.update(contact)
    try store.execute(request)

    return Self.makeItem(try cnContact(withID: contact.identifier))
  }

  func deleteContacts(ids: [String]) throws -> Int {
    // Resolve every id first so a bad id deletes nothing.
    let contacts = try ids.map { id -> CNMutableContact in
      guard let contact = try cnContact(withID: id).mutableCopy() as? CNMutableContact else {
        throw ICLIError.operationFailed("Cannot delete contact: \(id)")
      }

      return contact
    }

    let request = CNSaveRequest()
    contacts.forEach(request.delete)
    try store.execute(request)
    return contacts.count
  }

  // MARK: - Lookup

  private func cnContact(withID id: String) throws -> CNContact {
    do {
      return try store.unifiedContact(withIdentifier: id, keysToFetch: Self.keysToFetch)
    } catch let error as CNError where error.code == .recordDoesNotExist {
      throw ICLIError.contactNotFound(id)
    }
  }

  private func cnGroup(named name: String) throws -> CNGroup {
    let match = try store.groups(matching: nil).first {
      $0.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }

    guard let match else { throw ICLIError.groupNotFound(name) }
    return match
  }

  // MARK: - Mapping

  // Notes are not fetched: CNContactNoteKey needs the com.apple.developer.contacts.notes
  // entitlement, which Apple must grant.
  private static var keysToFetch: [CNKeyDescriptor] {
    [
      CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
      CNContactIdentifierKey as CNKeyDescriptor,
      CNContactTypeKey as CNKeyDescriptor,
      CNContactGivenNameKey as CNKeyDescriptor,
      CNContactMiddleNameKey as CNKeyDescriptor,
      CNContactFamilyNameKey as CNKeyDescriptor,
      CNContactNicknameKey as CNKeyDescriptor,
      CNContactOrganizationNameKey as CNKeyDescriptor,
      CNContactDepartmentNameKey as CNKeyDescriptor,
      CNContactJobTitleKey as CNKeyDescriptor,
      CNContactEmailAddressesKey as CNKeyDescriptor,
      CNContactPhoneNumbersKey as CNKeyDescriptor,
      CNContactUrlAddressesKey as CNKeyDescriptor,
      CNContactPostalAddressesKey as CNKeyDescriptor,
      CNContactBirthdayKey as CNKeyDescriptor,
    ]
  }

  private static func makeItem(_ contact: CNContact) -> ContactItem {
    let formatted = CNContactFormatter.string(from: contact, style: .fullName) ?? ""

    let displayName =
      formatted.isEmpty
      ? (contact.organizationName.isEmpty ? "(No name)" : contact.organizationName)
      : formatted

    return ContactItem(
      id: contact.identifier,
      displayName: displayName,
      givenName: contact.givenName,
      middleName: contact.middleName,
      familyName: contact.familyName,
      nickname: contact.nickname,
      organizationName: contact.organizationName,
      departmentName: contact.departmentName,
      jobTitle: contact.jobTitle,
      emails: contact.emailAddresses.map { labeled($0, $0.value as String) },
      phones: contact.phoneNumbers.map { labeled($0, $0.value.stringValue) },
      urls: contact.urlAddresses.map { labeled($0, $0.value as String) },
      postalAddresses: contact.postalAddresses.map {
        let text = CNPostalAddressFormatter.string(from: $0.value, style: .mailingAddress)
        return labeled($0, text.replacingOccurrences(of: "\n", with: ", "))
      },
      birthday: contact.birthday.flatMap { components in
        guard let month = components.month, let day = components.day else { return nil }
        return ContactBirthday(year: components.year, month: month, day: day)
      }
    )
  }

  private static func dateComponents(_ birthday: ContactBirthday) -> DateComponents {
    DateComponents(year: birthday.year, month: birthday.month, day: birthday.day)
  }

  /// Removes values that match `remove`, then appends `add`. Fails if a value to remove is absent.
  private static func apply<Value>(
    current: [CNLabeledValue<Value>],
    value: (Value) -> String,
    remove: [String],
    matches: (String, String) -> Bool,
    kind: String,
    add: [CNLabeledValue<Value>]
  ) throws -> [CNLabeledValue<Value>] {
    var result = current

    for target in remove {
      let before = result.count
      result.removeAll { matches(value($0.value), target) }

      if result.count == before {
        throw ICLIError.invalidArgument("\(kind) not on contact: \(target)")
      }
    }

    return result + add
  }

  // MARK: - Labels

  private static let labelsByKey: [String: String] = [
    "home": CNLabelHome,
    "work": CNLabelWork,
    "school": CNLabelSchool,
    "other": CNLabelOther,
    "icloud": CNLabelEmailiCloud,
    "mobile": CNLabelPhoneNumberMobile,
    "iphone": CNLabelPhoneNumberiPhone,
    "main": CNLabelPhoneNumberMain,
    "home-fax": CNLabelPhoneNumberHomeFax,
    "work-fax": CNLabelPhoneNumberWorkFax,
    "other-fax": CNLabelPhoneNumberOtherFax,
    "pager": CNLabelPhoneNumberPager,
    "homepage": CNLabelURLAddressHomePage,
  ]

  private static func labeled<Value>(_ labeledValue: CNLabeledValue<Value>, _ text: String)
    -> ContactLabeledValue
  {
    ContactLabeledValue(label: labelKey(labeledValue.label), value: text)
  }

  private static func labelKey(_ label: String?) -> String? {
    guard let label, !label.isEmpty else { return nil }
    if let key = labelsByKey.first(where: { $0.value == label })?.key { return key }
    return CNLabeledValue<NSString>.localizedString(forLabel: label)
  }

  private static func cnLabel(_ key: String?, default fallback: String) -> String {
    guard let key else { return fallback }
    return labelsByKey[key] ?? fallback
  }

  private static func emailValue(_ value: ContactLabeledValue) -> CNLabeledValue<NSString> {
    CNLabeledValue(label: cnLabel(value.label, default: CNLabelHome), value: value.value as NSString)
  }

  private static func phoneValue(_ value: ContactLabeledValue) -> CNLabeledValue<CNPhoneNumber> {
    CNLabeledValue(
      label: cnLabel(value.label, default: CNLabelPhoneNumberMobile),
      value: CNPhoneNumber(stringValue: value.value)
    )
  }

  private static func urlValue(_ value: ContactLabeledValue) -> CNLabeledValue<NSString> {
    CNLabeledValue(
      label: cnLabel(value.label, default: CNLabelURLAddressHomePage),
      value: value.value as NSString
    )
  }
}
