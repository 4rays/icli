import Foundation

enum ContactListCommand {
  static func run(args: ParsedArgs, format: OutputFormat) async throws {
    let groupName = args.option("--group", "-g")

    var limit: Int?

    if let raw = args.option("--limit", "-n") {
      guard let value = Int(raw), value > 0 else {
        throw ICLIError.invalidArgument("--limit must be a positive integer")
      }

      limit = value
    }

    let items: [ContactItem] = try await AppClient.shared.send(
      .contactList,
      args: ContactListArgs(groupName: groupName, limit: limit)
    )

    Output.printContacts(items, format: format)
  }
}

enum ContactGroupsCommand {
  static func run(format: OutputFormat) async throws {
    let groups: [ContactGroup] = try await AppClient.shared.send(.contactGroups)
    Output.printContactGroups(groups, format: format)
  }
}
