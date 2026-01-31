//
//  WindowPickerPanel.swift
//  window
//
//  Created by timi on 2026-01-30.
//

import SwiftUI
import AppKit
import Combine

/// Shared state for keyboard navigation
class PickerState: ObservableObject {
    static let shared = PickerState()
    @Published var selectedIndex = 0
    @Published var windows: [WindowInfo] = []
    @Published var searchText = ""
    
    var filteredWindows: [WindowInfo] {
        if searchText.isEmpty {
            return windows
        }
        return windows.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.appName.localizedCaseInsensitiveContains(searchText)
        }
    }
    
    func moveUp() {
        // Move up one row (3 columns)
        let cols = 3
        if selectedIndex >= cols {
            selectedIndex -= cols
        }
    }
    
    func moveDown() {
        // Move down one row (3 columns)
        let cols = 3
        if selectedIndex + cols < filteredWindows.count {
            selectedIndex += cols
        }
    }
    
    func moveLeft() {
        // Move left by 1
        if selectedIndex > 0 {
            selectedIndex -= 1
        }
    }
    
    func moveRight() {
        // Move right by 1
        if selectedIndex < filteredWindows.count - 1 {
            selectedIndex += 1
        }
    }
    
    func selectCurrent() -> WindowInfo? {
        guard selectedIndex >= 0 && selectedIndex < filteredWindows.count else { return nil }
        return filteredWindows[selectedIndex]
    }
    
    func reset() {
        selectedIndex = 0
        searchText = ""
    }
}

/// Custom NSPanel that can become key window (required for text field focus)
class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Controller for the floating window picker panel
class WindowPickerController: ObservableObject {
    static let shared = WindowPickerController()
    
    private var panel: NSPanel?
    private var keyMonitor: Any?
    @Published var isVisible = false
    
    private let pickerState = PickerState.shared
    
    private init() {}
    
    func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }
    
    func show() {
        // Fetch windows synchronously for faster display
        let windows = WindowManager.shared.fetchAllWindows()
        pickerState.windows = windows
        pickerState.reset()
        
        // Start capturing thumbnails in the background
        if #available(macOS 12.3, *) {
            WindowManager.shared.captureAllThumbnails()
        }
        
        // Bring app to front
        NSApp.activate(ignoringOtherApps: true)
        
        if panel == nil {
            createPanel()
        }
        
        // Center on screen
        if let screen = NSScreen.main {
            let screenFrame = screen.visibleFrame
            let panelSize = CGSize(width: 800, height: 500)
            let origin = CGPoint(
                x: screenFrame.midX - panelSize.width / 2,
                y: screenFrame.midY - panelSize.height / 2
            )
            panel?.setFrame(NSRect(origin: origin, size: panelSize), display: true)
        }
        
        panel?.makeKeyAndOrderFront(nil)
        isVisible = true
        
        // Start key monitoring
        startKeyMonitor()
    }
    
    func hide() {
        stopKeyMonitor()
        panel?.orderOut(nil)
        isVisible = false
    }
    
    private func startKeyMonitor() {
        stopKeyMonitor()
        
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self = self else { return event }
            
            // Check if a text field is focused - if so, let most keys pass through
            let isTextFieldFocused = self.panel?.firstResponder is NSTextView || 
                                     self.panel?.firstResponder is NSTextField
            
            switch event.keyCode {
            case 53: // Escape - always handle
                self.hide()
                return nil
                
            case 36: // Return/Enter
                // Always select current window on Enter, even if searching
                if let window = self.pickerState.selectCurrent() {
                    self.hide()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        WindowManager.shared.focusWindow(window)
                    }
                    return nil
                }
                return event
                
            case 126: // Up arrow - always handle (single line text field)
                self.pickerState.moveUp()
                return nil
                
            case 125: // Down arrow - always handle (single line text field)
                self.pickerState.moveDown()
                return nil
                
            case 123: // Left arrow
                // Navigate grid if text field is NOT focused OR search is empty
                if !isTextFieldFocused || self.pickerState.searchText.isEmpty {
                    self.pickerState.moveLeft()
                    return nil
                }
                return event
                
            case 124: // Right arrow
                // Navigate grid if text field is NOT focused OR search is empty
                if !isTextFieldFocused || self.pickerState.searchText.isEmpty {
                    self.pickerState.moveRight()
                    return nil
                }
                return event
                
            default:
                return event
            }
        }
    }
    
    private func stopKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }
    
    private func createPanel() {
        // Use KeyablePanel with borderless style (custom subclass handles key status)
        let panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 500),
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        panel.level = .floating
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        let hostingView = NSHostingView(rootView: WindowPickerView())
        panel.contentView = hostingView
        
        self.panel = panel
    }
}

/// Main window picker view
struct WindowPickerView: View {
    @ObservedObject private var pickerState = PickerState.shared
    @ObservedObject private var windowManager = WindowManager.shared
    @State private var showingShortcutSheet = false
    @State private var windowForShortcut: WindowInfo?
    
    private let columns = [
        GridItem(.adaptive(minimum: 200, maximum: 220), spacing: 12)
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // Search bar
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.white.opacity(0.5))
                
                TextField("Search windows...", text: $pickerState.searchText)
                    .textFieldStyle(.plain)
                    .font(.title3)
                
                if !pickerState.searchText.isEmpty {
                    Button(action: { pickerState.searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }
                
                Text("⌥ Space")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.1))
                    .cornerRadius(6)
            }
            .padding()
            .background(Color.white.opacity(0.05))
            
            // Window grid
            if pickerState.filteredWindows.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "macwindow.on.rectangle")
                        .font(.system(size: 48))
                        .foregroundColor(.white.opacity(0.3))
                    
                    if !windowManager.hasAccessibilityPermission {
                        Text("Accessibility Permission Required")
                            .font(.headline)
                        Text("Grant access in System Settings to see windows")
                            .foregroundColor(.secondary)
                        Button("Open System Settings") {
                            windowManager.requestAccessibilityPermission()
                        }
                        .buttonStyle(.borderedProminent)
                    } else if pickerState.searchText.isEmpty {
                        Text("No Windows Found")
                            .font(.headline)
                        Text("Open some applications to see their windows here")
                            .foregroundColor(.secondary)
                    } else {
                        Text("No Matching Windows")
                            .font(.headline)
                        Text("Try a different search term")
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(Array(pickerState.filteredWindows.enumerated()), id: \.element.id) { index, window in
                                WindowTile(
                                    window: window,
                                    isSelected: index == pickerState.selectedIndex,
                                    onSelect: {
                                        selectWindow(window)
                                    },
                                    onAssignShortcut: {
                                        windowForShortcut = window
                                        showingShortcutSheet = true
                                    }
                                )
                                .id(index)
                            }
                        }
                        .padding()
                    }
                    .onChange(of: pickerState.selectedIndex) { _, newIndex in
                        withAnimation(.easeInOut(duration: 0.1)) {
                            proxy.scrollTo(newIndex, anchor: .center)
                        }
                    }
                }
            }
            
            // Footer
            HStack {
                Text("\(pickerState.filteredWindows.count) windows")
                    .foregroundColor(.secondary)
                
                Spacer()
                
                HStack(spacing: 16) {
                    KeyboardHint(keys: ["↑", "↓", "←", "→"], label: "Navigate")
                    KeyboardHint(keys: ["↩"], label: "Select")
                    KeyboardHint(keys: ["esc"], label: "Close")
                }
            }
            .font(.caption)
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.05))
        }
        .frame(width: 800, height: 500)
        .background(
            VisualEffectView(material: .hudWindow, blendingMode: .behindWindow)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.5), radius: 30, x: 0, y: 10)
        .sheet(isPresented: $showingShortcutSheet) {
            if let window = windowForShortcut {
                AssignShortcutSheet(window: window, isPresented: $showingShortcutSheet)
            }
        }
    }
    
    private func selectWindow(_ window: WindowInfo) {
        WindowPickerController.shared.hide()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            windowManager.focusWindow(window)
        }
    }
}

/// Keyboard hint display
struct KeyboardHint: View {
    let keys: [String]
    let label: String
    
    var body: some View {
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { key in
                Text(key)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.2))
                    .cornerRadius(4)
            }
            Text(label)
                .foregroundColor(.secondary)
        }
    }
}

/// Sheet for assigning shortcuts to windows
struct AssignShortcutSheet: View {
    let window: WindowInfo
    @Binding var isPresented: Bool
    @State private var shortcut: KeyboardShortcut?
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Assign Shortcut")
                .font(.headline)
            
            HStack(spacing: 8) {
                if let icon = window.appIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 32, height: 32)
                }
                VStack(alignment: .leading) {
                    Text(window.title)
                        .fontWeight(.medium)
                    Text(window.appName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color.white.opacity(0.05))
            .cornerRadius(8)
            
            ShortcutRecorderView(shortcut: $shortcut)
            
            HStack {
                Button("Cancel") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)
                
                Spacer()
                
                Button("Save") {
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .disabled(shortcut == nil)
            }
        }
        .padding()
        .frame(width: 350)
    }
}

/// Visual effect view for blur background
struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
