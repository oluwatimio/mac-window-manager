//
//  windowApp.swift
//  window
//
//  Created by timi on 2026-01-30.
//

import SwiftUI
import AppKit

@main
struct windowApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        // Menu bar extra with the picker accessible from menu
        MenuBarExtra("Window Switcher", systemImage: "rectangle.on.rectangle") {
            Button("Show Window Picker") {
                WindowPickerController.shared.show()
            }
            .keyboardShortcut("w", modifiers: [.option])
            
            Divider()
            
            SettingsLink {
                Text("Settings...")
            }
            .keyboardShortcut(",", modifiers: .command)
            
            Divider()
            
            Button("Quit") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        }
        
        Settings {
            SettingsView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        setupHotkeys()
        
        // Request accessibility on first launch if needed
        if !WindowManager.shared.hasAccessibilityPermission {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                WindowManager.shared.requestAccessibilityPermission()
            }
        }
        
        // Pre-fetch windows for faster first display
        WindowManager.shared.refresh()
    }
    
    private func setupHotkeys() {
        HotkeyManager.shared.loadSettings()
        
        HotkeyManager.shared.onMainHotkeyPressed = {
            WindowPickerController.shared.toggle()
        }
    }
}
