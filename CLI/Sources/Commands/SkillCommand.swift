import Foundation

/// Prints the agent skill shipped inside iCLI.app. It does not contact the app or need any
/// permission, so it works before the first `icli permission request`.
enum SkillCommand {
  static let resourceName = "icli-skill.md"

  static func run(args: [String]) throws {
    guard args.isEmpty else {
      throw ICLIError.invalidArgument("'icli skill' takes no arguments")
    }

    try FileHandle.standardOutput.write(contentsOf: contents())
  }

  static func contents() throws -> Data {
    if let app = AppLocator.appURL() {
      let bundled = app.appendingPathComponent("Contents/Resources/\(resourceName)")

      if FileManager.default.fileExists(atPath: bundled.path) {
        return try Data(contentsOf: bundled)
      }
    }

    #if DEBUG
      // A Debug build run from the build folder, before the app is built or installed.
      let source = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("skills/cli/SKILL.md")

      if FileManager.default.fileExists(atPath: source.path) {
        return try Data(contentsOf: source)
      }
    #endif

    throw ICLIError.operationFailed(
      "Cannot find the bundled skill (\(resourceName)) in \(AppPaths.appBundleName)."
    )
  }
}
