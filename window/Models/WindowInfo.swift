//
//  WindowInfo.swift
//  window
//
//  Created by timi on 2026-01-30.
//

import AppKit
import Carbon

/// Represents a window from any application on the system
struct WindowInfo: Identifiable, Hashable {
    let id: CGWindowID
    let title: String
    let appName: String
    let appBundleID: String
    let appIcon: NSImage?
    let ownerPID: pid_t
    let bounds: CGRect
    var thumbnail: NSImage?
    var assignedShortcut: KeyboardShortcut?
    var isMinimized: Bool = false
    var axElement: AXUIElement?  // Direct reference to the window for focusing
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: WindowInfo, rhs: WindowInfo) -> Bool {
        lhs.id == rhs.id
    }
}

/// Keyboard shortcut model for storing user-assigned shortcuts
struct KeyboardShortcut: Codable, Hashable, Equatable {
    let keyCode: UInt32
    let modifiers: UInt32
    let keyString: String
    
    var displayString: String {
        var parts: [String] = []
        if modifiers & UInt32(cmdKey) != 0 { parts.append("⌘") }
        if modifiers & UInt32(optionKey) != 0 { parts.append("⌥") }
        if modifiers & UInt32(controlKey) != 0 { parts.append("⌃") }
        if modifiers & UInt32(shiftKey) != 0 { parts.append("⇧") }
        parts.append(keyString.uppercased())
        return parts.joined()
    }
}

/// Stored shortcut assignment linking a window identifier to a shortcut
struct ShortcutAssignment: Codable, Identifiable {
    var id: String { windowIdentifier }
    let windowIdentifier: String  // Format: "bundleID:windowTitle"
    let shortcut: KeyboardShortcut
}
