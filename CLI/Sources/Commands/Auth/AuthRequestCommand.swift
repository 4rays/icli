import Foundation

enum PermissionRequestCommand {
  static func run(args: ParsedArgs, format: OutputFormat) async throws {
    let onlyReminders = args.hasFlag("--reminders", "--reminder")
    let onlyCalendars = args.hasFlag("--calendars", "--calendar")
    let onlyContacts = args.hasFlag("--contacts", "--contact")
    let requestAll = !onlyReminders && !onlyCalendars && !onlyContacts

    let payload: AuthStatusPayload = try await AppClient.shared.send(
      .authRequest,
      args: AuthRequestArgs(
        reminders: requestAll || onlyReminders,
        calendars: requestAll || onlyCalendars,
        contacts: requestAll || onlyContacts
      )
    )

    Output.printAuthStatus(payload, format: format)

    let failures: Set<AuthorizationStatus> = [
      .denied, .restricted, .writeOnly, .notDetermined, .unknown
    ]

    let statuses = [payload.reminders, payload.calendars, payload.contacts]

    if statuses.contains(where: failures.contains) {
      exit(1)
    }
  }
}
