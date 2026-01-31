//
//  ShortcutRecorderView.swift
//  window
//
//  Created by timi on 2026-01-30.
//

import SwiftUI
import Carbon

/// View for recording keyboard shortcuts
struct ShortcutRecorderView: View {
    @Binding var shortcut: KeyboardShortcut?
    @State private var isRecording = false
    @State private var displayText = "Click to record"
    
    var body: some View {
        Button(action: {
            isRecording = true
            displayText = "Press keys..."
        }) {
            HStack {
                if let shortcut = shortcut {
                    Text(shortcut.displayString)
                        .fontWeight(.medium)
                } else {
                    Text(displayText)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if shortcut != nil {
                    Button(action: { self.shortcut = nil }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minWidth: 150)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isRecording ? Color.blue.opacity(0.2) : Color.white.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isRecording ? Color.blue : Color.white.opacity(0.2), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .background(
            KeyRecorderRepresentable(
                isRecording: $isRecording,
                onShortcutRecorded: { recorded in
                    shortcut = recorded
                    isRecording = false
                    displayText = "Click to record"
                }
            )
        )
    }
}

/// NSViewRepresentable for handling key events
struct KeyRecorderRepresentable: NSViewRepresentable {
    @Binding var isRecording: Bool
    let onShortcutRecorded: (KeyboardShortcut) -> Void
    
    func makeNSView(context: Context) -> KeyRecorderView {
        let view = KeyRecorderView()
        view.onShortcutRecorded = onShortcutRecorded
        return view
    }
    
    func updateNSView(_ nsView: KeyRecorderView, context: Context) {
        if isRecording {
            nsView.window?.makeFirstResponder(nsView)
        }
    }
}

class KeyRecorderView: NSView {
    var onShortcutRecorded: ((KeyboardShortcut) -> Void)?
    
    override var acceptsFirstResponder: Bool { true }
    
    override func keyDown(with event: NSEvent) {
        // Require at least one modifier
        guard event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty == false else {
            return
        }
        
        var modifiers: UInt32 = 0
        if event.modifierFlags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if event.modifierFlags.contains(.option) { modifiers |= UInt32(optionKey) }
        if event.modifierFlags.contains(.control) { modifiers |= UInt32(controlKey) }
        if event.modifierFlags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        
        let keyString = HotkeyManager.keyString(for: UInt32(event.keyCode))
        
        let shortcut = KeyboardShortcut(
            keyCode: UInt32(event.keyCode),
            modifiers: modifiers,
            keyString: keyString
        )
        
        onShortcutRecorded?(shortcut)
    }
}
