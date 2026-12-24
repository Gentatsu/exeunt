import AppKit
import ApplicationServices

/// What can be seen of one app's windows, from two places that miss different things. Accessibility leaves out windows
/// on other Spaces, and says "unknown" for one going in or out of full screen; the window server knows them all.
struct WindowReading: Equatable {
    struct Listed: Equatable {
        /// Empty when the window doesn't say, as when the screen is locked.
        var subrole: String
        var minimised = false
    }

    /// The windows Accessibility lists, or nil if any couldn't be read.
    var listed: [Listed]?
    /// Windows the window server has on screen or on a Space that isn't showing, or nil if it couldn't be asked.
    var elsewhere: Int?

    /// Windows whose closing can be an app's last. On macOS 26 a minimised window can say it's a dialog.
    var standard: Int? { listed?.filter { $0.subrole == kAXStandardWindowSubrole || $0.minimised }.count }

    /// Every sign that the app still has a window, or nil if that can't be told. Dialogs count: they may be unsaved work.
    var open: Int? {
        guard let listed, let elsewhere else { return nil }
        let kept = listed.filter {
            $0.minimised || ["", kAXStandardWindowSubrole, kAXDialogSubrole, kAXSystemDialogSubrole].contains($0.subrole)
        }
        return max(kept.count, elsewhere)
    }

    /// Not listed but still there: a window fading out, on its way in or out of full screen, or on another Space.
    var isChanging: Bool { standard == 0 && (elsewhere ?? 0) > 0 }
}

/// Private, used by AltTab and yabai: the Spaces windows are on, by mask (6: only Spaces that aren't showing).
@_silgen_name("CGSMainConnectionID") private func CGSMainConnectionID() -> Int32
@_silgen_name("CGSCopySpacesForWindows")
private func CGSCopySpacesForWindows(_ cid: Int32, _ mask: Int32, _ windows: CFArray) -> Unmanaged<CFArray>?

extension WindowReading {
    init(pid: pid_t) {
        listed = Self.listed(pid)
        elsewhere = Self.elsewhere(pid)
    }

    static func listed(_ pid: pid_t) -> [Listed]? {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &value)
        if err == .noValue { return [] }
        guard err == .success, let windows = value as? [AXUIElement] else { return nil }
        var found: [Listed] = []
        for window in windows {
            var subrole: CFTypeRef?, minimised: CFTypeRef?
            let err = AXUIElementCopyAttributeValue(window, kAXSubroleAttribute as CFString, &subrole)
            guard [.success, .noValue, .attributeUnsupported].contains(err) else { return nil }
            AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &minimised)
            found.append(Listed(subrole: subrole as? String ?? "", minimised: minimised as? Bool ?? false))
        }
        return found
    }

    /// `.optionAll` also lists hidden helper windows and closed ones an app keeps for later. Those are on no Space.
    private static func elsewhere(_ pid: pid_t) -> Int? {
        guard let all = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]] else { return nil }
        let mine = all.filter { $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0 }
        var count = 0
        for window in mine {
            if window[kCGWindowIsOnscreen as String] as? Bool == true {
                if window[kCGWindowAlpha as String] as? Double ?? 1 > 0 { count += 1 }
                continue
            }
            guard let id = window[kCGWindowNumber as String] as? Int,
                  let spaces = CGSCopySpacesForWindows(CGSMainConnectionID(), 6, [id] as CFArray)?.takeRetainedValue() as? [Any]
            else { return nil }
            if !spaces.isEmpty { count += 1 }
        }
        return count
    }
}
