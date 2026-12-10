import Foundation

enum ContactEditCommand {
  static func run(args: ParsedArgs, format: OutputFormat) async throws {
    guard let id = args.positionals.first else {
      throw ICLIError.missingArgument("id")
    }

    var update = ContactUpdate(
      givenName: args.option("--first"),
      familyName: args.option("--last"),
      nickname: args.option("--nickname"),
      organizationName: args.option("--org"),
      jobTitle: args.option("--job-title"),
      addEmails: args.options("--add-email").map(ContactLabel.parse),
      removeEmails: args.options("--remove-email"),
      addPhones: args.options("--add-phone").map(ContactLabel.parse),
      removePhones: args.options("--remove-phone"),
      addURLs: args.options("--add-url").map(ContactLabel.parse),
      removeURLs: args.options("--remove-url")
    )

    if let raw = args.option("--birthday", "-b") {
      if raw.lowercased() == "none" {
        update.clearBirthday = true
      } else if let birthday = ContactBirthday(string: raw) {
        update.birthday = birthday
      } else {
        throw ICLIError.invalidArgument("Birthday must be YYYY-MM-DD, MM-DD, or none: \(raw)")
      }
    }

    guard !update.isEmpty else {
      throw ICLIError.missingArgument("at least one field to change")
    }

    let item: ContactItem = try await AppClient.shared.send(
      .contactEdit,
      args: ContactEditArgs(id: id, update: update)
    )

    switch format {
    case .human:
      print("Updated: \(item.displayName)")

    case .plain:
      print(item.id)

    case .json:
      Output.printContactDetail(item, format: format)
    }
  }
}
