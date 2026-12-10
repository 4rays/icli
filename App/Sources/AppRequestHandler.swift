import Foundation

final class AppRequestHandler: @unchecked Sendable {
    private let remindersStore = RemindersStore()
    private let calendarsStore = CalendarsStore()
    private let contactsStore = ContactsStore()

    func handle(_ request: AppRequestEnvelope) async -> AppResponseEnvelope {
        do {
            guard let operation = AppOperation(rawValue: request.op) else {
                throw ICLIError.invalidArgument("Unknown app operation: \(request.op)")
            }

            switch operation {
            case .appShowSettings:
                await MainActor.run {
                    AppWindowRouter.shared.showSettings()
                }
                return try success(request, EmptyArgs())
            case .authStatus:
                let result = await AppAuthorization.status()
                return try success(request, result)
            case .authRequest:
                let args = try decodeArgs(request, as: AuthRequestArgs.self)
                let result = try await AppAuthorization.request(args)
                return try success(request, result)
            case .reminderList:
                let args = try decodeArgs(request, as: ReminderListArgs.self)
                try await remindersStore.requestAccess()
                let items = try await remindersStore.reminders(in: args.listName, includeCompleted: args.includeCompleted)
                return try success(request, items)
            case .reminderLists:
                try await remindersStore.requestAccess()
                let lists = await remindersStore.lists()
                return try success(request, lists)
            case .reminderAdd:
                let args = try decodeArgs(request, as: ReminderAddArgs.self)
                try await remindersStore.requestAccess()
                let item = try await remindersStore.createReminder(args.draft, listName: args.listName)
                return try success(request, item)
            case .reminderEdit:
                let args = try decodeArgs(request, as: ReminderEditArgs.self)
                try await remindersStore.requestAccess()
                let item = try await remindersStore.updateReminder(id: args.id, update: args.update)
                return try success(request, item)
            case .reminderComplete:
                let args = try decodeArgs(request, as: ReminderIDsArgs.self)
                try await remindersStore.requestAccess()
                let count = try await remindersStore.completeReminders(ids: args.ids)
                return try success(request, CountPayload(count: count))
            case .reminderDelete:
                let args = try decodeArgs(request, as: ReminderIDsArgs.self)
                try await remindersStore.requestAccess()
                let count = try await remindersStore.deleteReminders(ids: args.ids)
                return try success(request, CountPayload(count: count))
            case .calendarList:
                try await calendarsStore.requestAccess()
                let calendars = await calendarsStore.calendars()
                return try success(request, calendars)
            case .calendarEvents:
                let args = try decodeArgs(request, as: CalendarEventsArgs.self)
                try await calendarsStore.requestAccess()
                let events = try await calendarsStore.events(
                    start: args.start,
                    end: args.end,
                    calendarName: args.calendarName
                )
                return try success(request, events)
            case .calendarAdd:
                let args = try decodeArgs(request, as: CalendarAddArgs.self)
                try await calendarsStore.requestAccess()
                let event = try await calendarsStore.createEvent(args.draft)
                return try success(request, event)
            case .calendarDelete:
                let args = try decodeArgs(request, as: CalendarDeleteArgs.self)
                try await calendarsStore.requestAccess()
                try await calendarsStore.deleteEvent(id: args.id)
                return try success(request, CountPayload(count: 1))

            case .contactList:
                let args = try decodeArgs(request, as: ContactListArgs.self)
                try await contactsStore.requestAccess()
                let items = try await contactsStore.contacts(inGroup: args.groupName, limit: args.limit)
                return try success(request, items)

            case .contactSearch:
                let args = try decodeArgs(request, as: ContactSearchArgs.self)
                try await contactsStore.requestAccess()
                let items = try await contactsStore.search(args.query, field: args.field)
                return try success(request, items)

            case .contactShow:
                let args = try decodeArgs(request, as: ContactIDArgs.self)
                try await contactsStore.requestAccess()
                let item = try await contactsStore.contact(id: args.id)
                return try success(request, item)

            case .contactAdd:
                let args = try decodeArgs(request, as: ContactAddArgs.self)
                try await contactsStore.requestAccess()
                let item = try await contactsStore.createContact(args.draft, groupName: args.groupName)
                return try success(request, item)

            case .contactEdit:
                let args = try decodeArgs(request, as: ContactEditArgs.self)
                try await contactsStore.requestAccess()
                let item = try await contactsStore.updateContact(id: args.id, update: args.update)
                return try success(request, item)

            case .contactDelete:
                let args = try decodeArgs(request, as: ContactIDsArgs.self)
                try await contactsStore.requestAccess()
                let count = try await contactsStore.deleteContacts(ids: args.ids)
                return try success(request, CountPayload(count: count))

            case .contactGroups:
                try await contactsStore.requestAccess()
                let groups = try await contactsStore.groups()
                return try success(request, groups)
            }
        } catch {
            return failure(request, error: error)
        }
    }

    private func decodeArgs<T: Decodable>(_ request: AppRequestEnvelope, as type: T.Type) throws -> T {
        if T.self == EmptyArgs.self, request.args == nil {
            return EmptyArgs() as! T
        }

        guard let args = request.args else {
            throw ICLIError.missingArgument("args")
        }
        return try args.decode(T.self)
    }

    private func success<T: Encodable>(
        _ request: AppRequestEnvelope,
        _ result: T
    ) throws -> AppResponseEnvelope {
        AppResponseEnvelope(
            id: request.id,
            ok: true,
            result: try JSONValue.encode(result),
            error: nil
        )
    }

    private func failure(_ request: AppRequestEnvelope, error: Error) -> AppResponseEnvelope {
        let payload: AppErrorPayload

        if let icliError = error as? ICLIError {
            switch icliError {
            case .accessDenied:
                payload = AppErrorPayload(
                    code: AppErrorCode.permissionDenied.rawValue,
                    message: icliError.localizedDescription
                )

            case .listNotFound, .reminderNotFound, .calendarNotFound, .eventNotFound,
                .contactNotFound, .groupNotFound:
                payload = AppErrorPayload(
                    code: AppErrorCode.notFound.rawValue,
                    message: icliError.localizedDescription
                )
            case .missingArgument, .invalidArgument:
                payload = AppErrorPayload(
                    code: AppErrorCode.validationFailed.rawValue,
                    message: icliError.localizedDescription
                )
            case .operationFailed:
                payload = AppErrorPayload(
                    code: AppErrorCode.internalFailure.rawValue,
                    message: icliError.localizedDescription
                )
            }
        } else {
            payload = AppErrorPayload(
                code: AppErrorCode.internalFailure.rawValue,
                message: error.localizedDescription
            )
        }

        return AppResponseEnvelope(
            id: request.id,
            ok: false,
            result: nil,
            error: payload
        )
    }
}
