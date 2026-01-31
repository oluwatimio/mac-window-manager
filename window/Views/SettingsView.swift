//
//  SettingsView.swift
//  window
//
//  Created by timi on 2026-01-30.
//

import SwiftUI
import ServiceManagement

/// Settings/Preferences view
struct SettingsView: View {
    @ObservedObject var hotkeyManager = HotkeyManager.shared
    @State private var mainShortcut: KeyboardShortcut?
    @State private var launchAtLogin = false
    @State private var showAccessibilityAlert = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Settings")
                    .font(.title2)
                    .fontWeight(.semibold)
                Spacer()
            }
            .padding()
            .background(Color.white.opacity(0.05))
            
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Hotkey Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Global Shortcut")
                            .font(.headline)
                        
                        HStack {
                            Text("Open Window Picker")
                                .foregroundColor(.secondary)
                            Spacer()
                            ShortcutRecorderView(shortcut: $mainShortcut)
                                .frame(width: 180)
                        }
                        
                        Text("Press this shortcut anywhere to open the window picker")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)
                    
                    // General Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("General")
                            .font(.headline)
                        
                        Toggle("Launch at Login", isOn: $launchAtLogin)
                            .onChange(of: launchAtLogin) { _, newValue in
                                setLaunchAtLogin(newValue)
                            }
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)
                    
                    // Accessibility Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Accessibility")
                            .font(.headline)
                        
                        HStack {
                            if WindowManager.shared.hasAccessibilityPermission {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                Text("Accessibility access granted")
                            } else {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text("Accessibility access required")
                            }
                            
                            Spacer()
                            
                            if !WindowManager.shared.hasAccessibilityPermission {
                                Button("Grant Access") {
                                    WindowManager.shared.requestAccessibilityPermission()
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                        
                        Text("Window Switcher needs accessibility access to see and switch between windows from other apps.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)
                    
                    // About Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("About")
                            .font(.headline)
                        
                        HStack {
                            Text("Window Switcher")
                                .fontWeight(.medium)
                            Spacer()
                            Text("v1.0.0")
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)
                }
                .padding()
            }
        }
        .frame(width: 450, height: 500)
        .background(Color(NSColor.windowBackgroundColor))
        .onAppear {
            mainShortcut = hotkeyManager.mainShortcut
        }
        .onChange(of: mainShortcut) { _, newValue in
            if let shortcut = newValue {
                hotkeyManager.setMainShortcut(shortcut)
            }
        }
    }
    
    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Failed to set launch at login: \(error)")
        }
    }
}

#Preview {
    SettingsView()
        .preferredColorScheme(.dark)
}
