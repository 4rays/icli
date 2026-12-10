import Foundation

enum ContactDeleteCommand {
  static func run(args: ParsedArgs, format: OutputFormat) async throws {
    let ids = args.positionals

    guard !ids.isEmpty else {
      throw ICLIError.missingArgument("id")
    }

    let result: CountPayload = try await AppClient.shared.send(
      .contactDelete,
      args: ContactIDsArgs(ids: ids)
    )

    switch format {
    case .human:
      print("Deleted \(result.count) contact(s).")

    case .plain:
      print(result.count)

    case .json:
      print("{\"deleted\":\(result.count)}")
    }
  }
}
