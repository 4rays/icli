import Foundation

enum ContactAddCommand {
  static func run(args: ParsedArgs, format: OutputFormat) async throws {
    let fullName = args.positionals.joined(separator: " ")
    let split = ContactMatching.splitName(fullName)

    var draft = ContactDraft(
      givenName: nonEmpty(args.option("--first")) ?? split.given,
      familyName: nonEmpty(args.option("--last")) ?? split.family,
      nickname: nonEmpty(args.option("--nickname")),
      organizationName: nonEmpty(args.option("--org")),
      jobTitle: nonEmpty(args.option("--job-title")),
      emails: args.options("--email", "-e").map(ContactLabel.parse),
      phones: args.options("--phone", "-p").map(ContactLabel.parse),
      urls: args.options("--url", "-u").map(ContactLabel.parse)
    )

    if let raw = args.option("--birthday", "-b") {
      guard let birthday = ContactBirthday(string: raw) else {
        throw ICLIError.invalidArgument("Birthday must be YYYY-MM-DD or MM-DD: \(raw)")
      }

      draft.birthday = birthday
    }

    guard draft.hasIdentity else {
      throw ICLIError.missingArgument("name (positional, --first, --last) or --org")
    }

    let item: ContactItem = try await AppClient.shared.send(
      .contactAdd,
      args: ContactAddArgs(draft: draft, groupName: args.option("--group", "-g"))
    )

    switch format {
    case .human:
      print("Added: \(item.displayName)")

    case .plain:
      print(item.id)

    case .json:
      Output.printContactDetail(item, format: format)
    }
  }

  private static func nonEmpty(_ value: String?) -> String? {
    guard let value, !value.isEmpty else { return nil }
    return value
  }
}
