//
//  WindowTile.swift
//  window
//
//  Created by timi on 2026-01-30.
//

import SwiftUI

/// Individual tile showing a window with its thumbnail and info
struct WindowTile: View {
    let window: WindowInfo
    let isSelected: Bool
    let onSelect: () -> Void
    let onAssignShortcut: () -> Void
    
    @ObservedObject private var windowManager = WindowManager.shared
    @State private var isHovered = false
    
    private var thumbnail: NSImage? {
        windowManager.thumbnails[window.id]
    }
    
    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 8) {
                // Thumbnail
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.opacity(0.05))
                        .frame(width: 180, height: 120)
                    
                    if let thumbnail = thumbnail {
                        Image(nsImage: thumbnail)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 170, height: 110)
                            .cornerRadius(6)
                    } else if let icon = window.appIcon {
                        // Show app icon as fallback while loading
                        VStack(spacing: 8) {
                            Image(nsImage: icon)
                                .resizable()
                                .frame(width: 40, height: 40)
                            
                            ProgressView()
                                .scaleEffect(0.6)
                                .opacity(0.5)
                        }
                    } else {
                        Image(systemName: "macwindow")
                            .font(.system(size: 40))
                            .foregroundColor(.white.opacity(0.3))
                    }
                    
                    // Badges
                    VStack {
                        HStack {
                            // Minimized badge
                            if window.isMinimized {
                                Text("Minimized")
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.orange)
                                    .foregroundColor(.white)
                                    .cornerRadius(4)
                            }
                            
                            Spacer()
                            
                            // Shortcut badge
                            if let shortcut = window.assignedShortcut {
                                Text(shortcut.displayString)
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .cornerRadius(4)
                            }
                        }
                        Spacer()
                    }
                    .padding(4)
                }
                
                // App icon and title
                HStack(spacing: 6) {
                    if let icon = window.appIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 16, height: 16)
                    }
                    
                    Text(window.title)
                        .font(.caption)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundColor(.white)
                }
                .frame(width: 170, alignment: .leading)
                
                Text(window.appName)
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.6))
                    .frame(width: 170, alignment: .leading)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.blue.opacity(0.4) : (isHovered ? Color.white.opacity(0.1) : Color.clear))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .contextMenu {
            Button("Assign Shortcut...") {
                onAssignShortcut()
            }
            if window.assignedShortcut != nil {
                Button("Remove Shortcut") {
                    // Handle remove
                }
            }
        }
    }
}
