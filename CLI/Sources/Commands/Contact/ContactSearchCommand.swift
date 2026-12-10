import Foundation

enum ContactSearchCommand {
  static func run(args: ParsedArgs, format: OutputFormat) async throws {
    let forced = ContactSearchField.allCases.filter { args.hasFlag("--\($0.rawValue)") }

    guard forced.count <= 1 else {
      throw ICLIError.invalidArgument("Use only one of --name, --email, --phone")
    }

    // `--email jane@x.com` makes the query the flag's value, so read it back from there too.
    let flagValue = forced.first.flatMap { args.option("--\($0.rawValue)") }
    let query = ([flagValue].compactMap { $0 } + args.positionals).joined(separator: " ")

    guard !query.isEmpty else {
      throw ICLIError.missingArgument("query")
    }

    let field = forced.first ?? ContactSearchField.infer(from: query)

    let items: [ContactItem] = try await AppClient.shared.send(
      .contactSearch,
      args: ContactSearchArgs(query: query, field: field)
    )

    Output.printContacts(items, format: format)
  }
}

enum ContactShowCommand {
  static func run(args: ParsedArgs, format: OutputFormat) async throws {
    guard let id = args.positionals.first else {
      throw ICLIError.missingArgument("id")
    }

    let item: ContactItem = try await AppClient.shared.send(
      .contactShow,
      args: ContactIDArgs(id: id)
    )

    Output.printContactDetail(item, format: format)
  }
}
