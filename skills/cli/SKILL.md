---
name: icli
description: This skill should be used when the user asks to "add a reminder", "add an event", "list reminders", "list events", "complete a reminder", "add to my calendar", "delete a reminder", "delete an event", "check permissions", "request permissions", "create a reminder", "create an event", "show reminders", "show calendar events", "find a contact", "look up a phone number", "add a contact", "edit a contact", "delete a contact", "list contact groups", or any task involving managing Apple Reminders, Calendar, or Contacts from the terminal using icli. Read the current instructions with `icli skill`.
version: 0.1.0
---

# icli

icli is a macOS accessory app with a CLI for managing Apple Reminders, Calendar events, and Contacts. The CLI communicates with the app over a Unix socket and launches `iCLI.app` if it is not already running.

## Command Structure

```
icli <group> <command> [options]

GROUPS:
  reminder    Manage Apple Reminders
  calendar    Manage Apple Calendar events
  contact     Manage Apple Contacts
  permission  Manage system permissions
  status      Show permission status
  settings    Open iCLI settings
  skill       Print this skill, as shipped with the installed version
```

Global option: `--format human|json|plain` (default: human)

---

## Reminders

### List reminders

```bash
icli reminder list                        # all incomplete reminders
icli reminder list --completed            # include completed
icli reminder list --list "Shopping"      # filter by list name
```

Output format: `- Title  [List]  due DATE  (priority)`

### List reminder lists

```bash
icli reminder lists
```

### Add a reminder

```bash
icli reminder add "Buy oat milk"
icli reminder add "Call dentist" --list "Health"
icli reminder add "Submit report" --due "2026-06-01 09:00" --priority high
icli reminder add "Read book" --notes "Start with chapter 3"
```

Options:
- `--list <name>` — target list (default: system default)
- `--due <datetime>` — due date: `today`, `tomorrow`, `yesterday`, `now`, ISO 8601, `YYYY-MM-DD`, `YYYY-MM-DD HH:mm`, or `YYYY-MM-DD HH:mm:ss`
- `--priority none|low|medium|high`
- `--notes <text>`
- `--url <url>`

### Complete a reminder

```bash
icli reminder complete <id>
icli reminder complete <id1> <id2> <id3>   # multiple at once
```

Get IDs from `icli reminder list --format plain` (first column).

### Edit a reminder

```bash
icli reminder edit <id> --title "New title"
icli reminder edit <id> --due "2026-07-01" --priority medium
icli reminder edit <id> --due none          # clear due date
icli reminder edit <id> --url none          # clear URL
icli reminder edit <id> --list "Work"       # move to different list
```

### Delete a reminder

```bash
icli reminder delete <id>
icli reminder delete <id1> <id2>
```

---

## Calendar

### List calendars

```bash
icli calendar list
```

### List events

```bash
icli calendar events                              # next 7 days
icli calendar events --start 2026-06-01           # from date
icli calendar events --start 2026-06-01 --end 2026-06-30
icli calendar events --calendar "Work"            # filter by calendar
```

### Add an event

```bash
icli calendar add "Team standup" --start "2026-06-02 09:00" --end "2026-06-02 09:30"
icli calendar add "Conference" --start 2026-06-10 --end 2026-06-12 --all-day
icli calendar add "Lunch" --start "2026-06-03 12:00" --end "2026-06-03 13:00" --calendar "Personal"
icli calendar add "Meeting" --start "2026-06-04 10:00" --end "2026-06-04 11:00" --location "Office" --notes "Bring laptop"
```

Options:
- `--start <datetime>` — required
- `--end <datetime>` — required
- `--calendar <name>` — target calendar; a missing name fails instead of using the default calendar
- `--all-day` — all-day event (use date only for start/end)
- `--location <text>`
- `--notes <text>`
- `--url <url>`

### Delete an event

```bash
icli calendar delete <id>
```

Get IDs from `icli calendar events --format plain` (first column).

---

## Contacts

### List and search

```bash
icli contact list                         # all contacts, in the user's sort order
icli contact list --group "Family" --limit 20
icli contact search "Jane"                # name search
icli contact search jane@acme.com         # an @ means email search
icli contact search "+46 70 123 45 67"    # digits and phone punctuation mean phone search
icli contact search "555" --name          # force the field: --name, --email, or --phone
icli contact show <id>                    # all fields
icli contact groups                       # groups with member counts
```

Output format: `Name  [Organization]  ✉ first-email  ☎ first-phone`

### Add a contact

```bash
icli contact add "Jane Doe" --email work:jane@acme.com --phone mobile:+46701234567
icli contact add --first Jane --last "van Doe" --org Acme --job-title CTO
icli contact add --org "Acme AB" --url https://acme.com      # company card
icli contact add "Jane Doe" --birthday 1990-05-14 --group "Work"
```

Options:
- `<full name>` — first word is the given name, the rest is the family name
- `--first`, `--last`, `--nickname`, `--org`, `--job-title`
- `--email`, `--phone`, `--url` — repeatable; prefix with `label:` (default labels: home, mobile, homepage)
- `--birthday YYYY-MM-DD` or `MM-DD` (no year)
- `--group <name>` — add to an existing group

Labels: `home`, `work`, `school`, `other`, `icloud`, `mobile`, `iphone`, `main`, `home-fax`, `work-fax`, `other-fax`, `pager`, `homepage`.

### Edit a contact

```bash
icli contact edit <id> --job-title "VP Engineering" --org "New Co"
icli contact edit <id> --nickname ''               # empty value clears a field
icli contact edit <id> --birthday none             # clear birthday
icli contact edit <id> --add-email work:j@new.co --remove-email jane@acme.com
icli contact edit <id> --remove-phone "070 123 45 67"   # matches +46 70 123 45 67: formatting, a leading 0, and a country code are ignored
```

### Delete contacts

```bash
icli contact delete <id>
icli contact delete <id1> <id2>     # all ids are checked first; one bad id deletes nothing
```

Get IDs from `icli contact list --format plain` or `icli contact search <query> --format plain` (first column).

Not supported yet: notes (needs an Apple-granted entitlement), postal address edits (read-only), group create or delete, images.

---

## Permissions

```bash
icli status                        # check current permission status
icli permission request            # request Reminders, Calendar, and Contacts
icli permission request --reminders
icli permission request --calendars
icli permission request --contacts
icli permission reset              # reset TCC permissions (then relaunch iCLI + re-request)
icli settings                      # open iCLI settings window
```

---

## Getting IDs

To get reminder or event IDs for complete/edit/delete operations, use plain format:

```bash
icli reminder list --format plain   # tab-separated: id, list, completed, priority, due, completionDate, title
icli calendar events --format plain # tab-separated: id, calendar, start, end, allDay, location, title
icli contact list --format plain    # tab-separated: id, name, organization, first email, first phone
```

The ID is always the first column.

## JSON Output

All commands support `--format json` for structured output — useful when scripting or piping to other tools.

```bash
icli reminder list --format json
icli calendar events --format json
icli contact show <id> --format json
```
