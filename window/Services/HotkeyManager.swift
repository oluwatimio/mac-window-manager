//
//  HotkeyManager.swift
//  window
//
//  Created by timi on 2026-01-30.
//

import AppKit
import Carbon
import Combine

/// Manages global keyboard shortcuts using Carbon Event Tap to consume events
class HotkeyManager: ObservableObject {
    static let shared = HotkeyManager()
    
    @Published var mainShortcut: KeyboardShortcut
    @Published var isRecording = false
    
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    
    var onMainHotkeyPressed: (() -> Void)?
    var onWindowShortcutPressed: ((String) -> Void)?
    
    private init() {
        // Default: Option + Space
        self.mainShortcut = KeyboardShortcut(
            keyCode: UInt32(kVK_Space),
            modifiers: UInt32(optionKey),
            keyString: "Space"
        )
    }
    
    /// Start listening for the global hotkey
    func startListening() {
        stopListening()
        
        let eventMask = (1 << CGEventType.keyDown.rawValue)
        
        // Create an event tap
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: { (proxy, type, event, refcon) -> Unmanaged<CGEvent>? in
                let manager = Unmanaged<HotkeyManager>.fromOpaque(refcon!).takeUnretainedValue()
                
                if type == .keyDown {
                    // Check for Option + Space
                    let flags = event.flags
                    let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                    
                    let isOption = flags.contains(.maskAlternate)
                    let isCmd = flags.contains(.maskCommand)
                    let isCtrl = flags.contains(.maskControl)
                    let isShift = flags.contains(.maskShift)
                    
                    // Main hotkey: Option + Space
                    if keyCode == kVK_Space && isOption && !isCmd && !isCtrl && !isShift {
                        DispatchQueue.main.async {
                            manager.onMainHotkeyPressed?()
                        }
                        return nil // Consume event
                    }
                }
                
                return Unmanaged.passRetained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            print("Failed to create event tap")
            return
        }
        
        self.eventTap = tap
        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        
        self.runLoopSource = runLoopSource
        print("HotkeyManager: Started listening for Option+Space via Event Tap")
    }
    
    /// Stop listening
    func stopListening() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
            runLoopSource = nil
        }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            eventTap = nil
        }
    }
    
    /// Update the main shortcut
    func setMainShortcut(_ shortcut: KeyboardShortcut) {
        mainShortcut = shortcut
        saveSettings()
    }
    
    // MARK: - Persistence
    
    private func saveSettings() {
        if let data = try? JSONEncoder().encode(mainShortcut) {
            UserDefaults.standard.set(data, forKey: "mainShortcut")
        }
    }
    
    func loadSettings() {
        if let data = UserDefaults.standard.data(forKey: "mainShortcut"),
           let shortcut = try? JSONDecoder().decode(KeyboardShortcut.self, from: data) {
            mainShortcut = shortcut
        }
        startListening()
    }
    
    deinit {
        stopListening()
    }
}

// MARK: - Key Code Helpers

extension HotkeyManager {
    static func keyString(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "Return"
        case kVK_Tab: return "Tab"
        case kVK_Escape: return "Esc"
        case kVK_Delete: return "Delete"
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        default: return "?"
        }
    }
}
