import Foundation

enum ContactCommand {
  static func run(args: [String], format: OutputFormat) async throws {
    if args.isEmpty || args.first == "--help" || args.first == "-h" {
      printHelp()
      return
    }

    var args = args

    let cmd = args.removeFirst()
    let parsed = ParsedArgs(args)

    switch cmd {
    case "list", "ls":
      try await ContactListCommand.run(args: parsed, format: format)

    case "search", "find":
      try await ContactSearchCommand.run(args: parsed, format: format)

    case "show":
      try await ContactShowCommand.run(args: parsed, format: format)

    case "groups":
      try await ContactGroupsCommand.run(format: format)

    case "add":
      try await ContactAddCommand.run(args: parsed, format: format)

    case "edit":
      try await ContactEditCommand.run(args: parsed, format: format)

    case "delete", "rm", "remove":
      try await ContactDeleteCommand.run(args: parsed, format: format)

    default:
      throw ICLIError.operationFailed("Unknown contact command: \(cmd)")
    }
  }

  static func printHelp() {
    print(
      """
      USAGE: icli contact <command> [options]

      COMMANDS:
        list      List contacts
        search    Search contacts by name, email, or phone
        show      Show all details of a contact
        groups    List contact groups with member counts
        add       Add a contact
        edit      Edit a contact
        delete    Delete contact(s)

      list options:
        --group <name>   Only contacts in this group
        --limit <n>      Show at most n contacts

      search options:
        <query>          Name, email, or phone (inferred)
        --name | --email | --phone   Force the search field

      show:
        <id>             Contact ID

      add options:
        <full name>                First word is the given name, the rest the family name
        --first <name>             Given name
        --last <name>              Family name
        --org <name>               Organization (alone, creates a company card)
        --job-title <title>        Job title
        --nickname <name>          Nickname
        --email [label:]<addr>     Email (repeatable; default label: home)
        --phone [label:]<number>   Phone (repeatable; default label: mobile)
        --url [label:]<url>        URL (repeatable; default label: homepage)
        --birthday <date>          YYYY-MM-DD or MM-DD
        --group <name>             Add to this group

      edit options:
        <id>                       Contact ID
        --first, --last, --org, --job-title, --nickname <value>
                                   Set a field ('' clears it)
        --birthday <date|none>     Set or clear the birthday
        --add-email [label:]<addr>     --remove-email <addr>
        --add-phone [label:]<number>   --remove-phone <number>
        --add-url [label:]<url>        --remove-url <url>
                                   Add or remove values (repeatable)

      delete:
        <id>...          One or more contact IDs

      Labels: \(ContactLabel.known.joined(separator: ", "))
      """)
  }
}
