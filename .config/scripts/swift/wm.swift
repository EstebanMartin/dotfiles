// wm - window layouts for the screen of the focused window, run from Shortcuts:
//   swift ~/.config/scripts/swift/wm.swift tile
//
// Interpreted on purpose: the Accessibility permission sticks to Apple's swift
// tool, while macOS sees every rebuilt (ad-hoc signed) binary as a new app
//
//   wm tile   focused window -> left half, every other window -> right half
//             (previous one on top); if both are already there, swap them
//   wm max    maximize every window, focused one on top
//   wm list   print the windows the layouts would act on, front to back

import Cocoa

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let usage = "usage: wm tile | max | list"
guard CommandLine.arguments.count == 2 else { fail(usage) }

// From Shortcuts, the permission that counts is the one granted to Shortcuts
guard AXIsProcessTrusted() else {
    let askForAccess = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
    AXIsProcessTrustedWithOptions(askForAccess)
    fail("Grant Accessibility access in System Settings > "
        + "Privacy & Security > Accessibility, then re-run.")
}

// A hung app would otherwise block every AX call for ~6s
AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.5)

// MARK: - Screens
// CGWindowList and AX start at the top left; NSScreen starts at the bottom left
let primaryHeight = NSScreen.screens[0].frame.height
let screens = NSScreen.screens.map(\.visibleFrame).map {
    CGRect(x: $0.minX, y: primaryHeight - $0.maxY,
           width: $0.width, height: $0.height)
}

/// The screen (visible frame, top-left coordinates) that holds most of `rect`
func screenFrame(containing rect: CGRect) -> CGRect {
    func overlap(_ s: CGRect) -> CGFloat {
        let i = s.intersection(rect)
        return i.isNull ? 0 : i.width * i.height
    }
    return screens.max { overlap($0) < overlap($1) }!
}

extension CGRect {
    /// Within 50px by default: terminals size windows to whole character cells, so a tiled one can fall short of the half
    func isNear(_ other: CGRect, within tolerance: CGFloat = 50) -> Bool {
        abs(minX - other.minX) < tolerance && abs(minY - other.minY) < tolerance
            && abs(width - other.width) < tolerance && abs(height - other.height) < tolerance
    }
}

// MARK: - Windows
// Gets the CGWindowID behind an AX window
// Private but stable: yabai, Rectangle and Amethyst rely on it
@_silgen_name("_AXUIElementGetWindow")
func _AXUIElementGetWindow(
    _ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>
) -> AXError

func windowID(_ element: AXUIElement) -> CGWindowID? {
    var id = CGWindowID(0)
    return _AXUIElementGetWindow(element, &id) == .success ? id : nil
}

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var ref: CFTypeRef?
    let result = AXUIElementCopyAttributeValue(element, name as CFString, &ref)
    return result == .success ? ref : nil
}

func axFrame(_ element: AXUIElement) -> CGRect? {
    var origin = CGPoint.zero, size = CGSize.zero
    guard let p = attribute(element, kAXPositionAttribute),
          AXValueGetValue(p as! AXValue, .cgPoint, &origin),
          let s = attribute(element, kAXSizeAttribute),
          AXValueGetValue(s as! AXValue, .cgSize, &size)
    else { return nil }
    return CGRect(origin: origin, size: size)
}

struct Window {
    let id: CGWindowID?  // nil when only AX knows the window
    let pid: pid_t
    let ax: AXUIElement
    let frame: CGRect  // before any moves

    func raise() {
        AXUIElementPerformAction(ax, kAXRaiseAction as CFString)
    }
}

/// Moves windows, toggling AXEnhancedUserInterface once per app instead of once per window
func move(_ windows: [Window], to frame: CGRect) {
    let screen = screenFrame(containing: frame)
    for (pid, group) in Dictionary(grouping: windows, by: \.pid) {
        // skip windows already in place (re-running a layout)
        let todo = group.filter { !$0.frame.isNear(frame, within: 2) }
        if todo.isEmpty { continue }

        // some apps (Chrome, Electron) animate or misplace moves while AXEnhancedUserInterface is on
        let app = AXUIElementCreateApplication(pid), enhancedUI = "AXEnhancedUserInterface" as CFString
        let wasEnhanced = attribute(app, enhancedUI as String) as? Bool == true
        if wasEnhanced { AXUIElementSetAttributeValue(app, enhancedUI, kCFBooleanFalse) }

        var origin = frame.origin, size = frame.size
        let p = AXValueCreate(.cgPoint, &origin)!, s = AXValueCreate(.cgSize, &size)!
        for w in todo {
            // size, position, size: the OS clamps a move that would push the old size off-screen.
            // When the window doesn't grow, the first size already makes room and the last one is redundant
            AXUIElementSetAttributeValue(w.ax, kAXSizeAttribute as CFString, s)
            AXUIElementSetAttributeValue(w.ax, kAXPositionAttribute as CFString, p)
            if frame.width > w.frame.width || frame.height > w.frame.height {
                AXUIElementSetAttributeValue(w.ax, kAXSizeAttribute as CFString, s)
            }

            // a window with a minimum size can end up wider than asked: pull it back inside the screen
            if frame.maxX >= screen.maxX - 1, let actual = axFrame(w.ax), actual.maxX > screen.maxX + 1 {
                var fixed = CGPoint(x: max(screen.minX, screen.maxX - actual.width), y: frame.minY)
                AXUIElementSetAttributeValue(w.ax, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &fixed)!)
            }
        }

        if wasEnhanced { AXUIElementSetAttributeValue(app, enhancedUI, kCFBooleanTrue) }
    }
}

/// Normal app windows on every screen, front to back, from CGWindowList only (cheap, no AX)
struct Candidate {
    let id: CGWindowID
    let pid: pid_t
    let frame: CGRect
}

func candidates() -> [Candidate] {
    let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        as? [[String: Any]] ?? []
    return info.compactMap { w in
        guard w[kCGWindowLayer as String] as? Int == 0,
              let id = w[kCGWindowNumber as String] as? CGWindowID,
              let pid = w[kCGWindowOwnerPID as String] as? pid_t,
              let bounds = w[kCGWindowBounds as String] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation: bounds),
              frame.width > 100, frame.height > 100
        else { return nil }
        return Candidate(id: id, pid: pid, frame: frame)
    }
}

/// AX is what can move a window; one AX query per app, with its windows indexed by ID
var axByApp: [pid_t: [CGWindowID: AXUIElement]] = [:]
func axWindow(_ c: Candidate) -> Window? {
    if axByApp[c.pid] == nil {
        let list = attribute(AXUIElementCreateApplication(c.pid), kAXWindowsAttribute) as? [AXUIElement] ?? []
        axByApp[c.pid] = Dictionary(list.compactMap { el in windowID(el).map { ($0, el) } }, uniquingKeysWith: { a, _ in a })
    }
    return axByApp[c.pid]![c.id].map { Window(id: c.id, pid: c.pid, ax: $0, frame: c.frame) }
}

// MARK: - Layouts
// Layouts apply to the screen of the frontmost app's focused window
let all = candidates()
guard let frontApp = NSWorkspace.shared.frontmostApplication else { fail("Could not find the frontmost app.") }
let pid = frontApp.processIdentifier
// AX sometimes has no focused window (app busy, Chromium still loading):
// the last fallback below covers that
let frontAX = AXUIElementCreateApplication(pid)
let focusedAX = attribute(frontAX, kAXFocusedWindowAttribute)
    .flatMap {
        CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil
    }
let focusedID = focusedAX.flatMap(windowID)
guard let current = focusedAX.flatMap({ (ax: AXUIElement) -> Window? in
        if let c = all.first(where: { $0.id == focusedID }) { return Window(id: c.id, pid: c.pid, ax: ax, frame: c.frame) }
        // not in the list when it is under 100px: still move it, with its frame from AX
        return axFrame(ax).map { Window(id: focusedID, pid: pid, ax: ax, frame: $0) }
    })
        // the app's topmost window is the focused one
        ?? all.first(where: { $0.pid == pid }).flatMap(axWindow) else {
    fail("Could not find the focused window of \(frontApp.localizedName ?? "pid \(pid)").")
}
if attribute(current.ax, "AXFullScreen") as? Bool == true {
    fail("The focused window is fullscreen: exit fullscreen first.")
}
let screen = screenFrame(containing: current.frame)
// AX is only queried for windows on this screen
let others = all.filter { $0.id != current.id && screenFrame(containing: $0.frame) == screen }.compactMap(axWindow)

switch CommandLine.arguments[1] {
case "tile":
    let (left, right) = screen.divided(atDistance: screen.width / 2, from: .minXEdge)
    // the frontmost window already in the right half, so a floating window elsewhere doesn't defeat the swap
    if current.frame.isNear(left), let previous = others.first(where: { $0.frame.isNear(right) }) {
        move([previous], to: left)
        move([current], to: right)
    } else {
        move(others, to: right)
        others.first?.raise()
        move([current], to: left)
    }
    current.raise()

case "max":
    move(others + [current], to: screen)
    current.raise()

case "list":
    print("screen \(screen)")
    for w in [current] + others {
        let app = NSRunningApplication(processIdentifier: w.pid)?.localizedName ?? "pid \(w.pid)"
        print("\(w.id == current.id ? "*" : " ") \(w.id.map(String.init) ?? "?")  \(app)  \(w.frame)")
    }

default:
    fail(usage)
}
