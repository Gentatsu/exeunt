import Foundation

/// Decides whether an app should be quit after a possible window close.
struct QuitPolicy: Equatable {
    enum Mode: String, CaseIterable {
        case allExcept, onlyListed
    }

    static let neverQuit: Set<String> = ["com.apple.finder", "uk.co.onibaku.exeunt"]

    var enabled = true
    var mode = Mode.allExcept
    var list: Set<String> = []

    /// Quits only when nothing at all is left. Windows that couldn't be read never quit an app.
    func shouldQuit(bundleID: String?, windowsBefore: Int, after: WindowReading) -> Bool {
        guard enabled, let id = bundleID, !Self.neverQuit.contains(id),
              windowsBefore > 0, after.open == 0 else { return false }
        return mode == .allExcept ? !list.contains(id) : list.contains(id)
    }
}
