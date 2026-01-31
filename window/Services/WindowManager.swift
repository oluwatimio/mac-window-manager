//
//  WindowManager.swift
//  window
//
//  Created by timi on 2026-01-30.
//

import AppKit
import ApplicationServices
import Combine
import ScreenCaptureKit

/// Represents a desktop/space
struct DesktopInfo: Identifiable, Hashable {
    let id: Int
    let name: String
    var windows: [WindowInfo]
}

/// Service for enumerating windows and managing window focus
class WindowManager: ObservableObject {
    static let shared = WindowManager()
    
    @Published var windows: [WindowInfo] = []
    @Published var thumbnails: [CGWindowID: NSImage] = [:]
    @Published var allWindowsByApp: [String: [WindowInfo]] = [:]
    
    // Cache for faster subsequent loads
    private var cachedApps: [pid_t: NSRunningApplication] = [:]
    private var lastRefresh: Date?
    private var thumbnailTasks: [CGWindowID: Task<Void, Never>] = [:]
    
    private init() {
        // Pre-cache running apps
        refreshAppCache()
    }
    
    private func refreshAppCache() {
        cachedApps = [:]
        for app in NSWorkspace.shared.runningApplications {
            cachedApps[app.processIdentifier] = app
        }
    }
    
    /// Check if accessibility permissions are granted
    var hasAccessibilityPermission: Bool {
        AXIsProcessTrusted()
    }
    
    /// Request accessibility permissions
    func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        AXIsProcessTrustedWithOptions(options as CFDictionary)
    }
    
    /// Check if screen recording permission is granted
    var hasScreenRecordingPermission: Bool {
        CGPreflightScreenCaptureAccess()
    }
    
    /// Request screen recording permission
    func requestScreenRecordingPermission() {
        CGRequestScreenCaptureAccess()
    }
    
    /// Fetch ALL windows from all applications using Accessibility API
    func fetchAllWindows() -> [WindowInfo] {
        guard hasAccessibilityPermission else {
            requestAccessibilityPermission()
            return []
        }
        
        // Refresh app cache if stale
        if lastRefresh == nil || Date().timeIntervalSince(lastRefresh!) > 5 {
            refreshAppCache()
            lastRefresh = Date()
        }
        
        var windowInfos: [WindowInfo] = []
        var windowsByApp: [String: [WindowInfo]] = [:]
        var seenWindows = Set<String>()
        
        // Get all running applications
        let runningApps = NSWorkspace.shared.runningApplications.filter { 
            $0.activationPolicy == .regular
        }
        
        for app in runningApps {
            let pid = app.processIdentifier
            
            // Skip our own app
            if pid == ProcessInfo.processInfo.processIdentifier {
                continue
            }
            
            let bundleID = app.bundleIdentifier ?? ""
            
            // Skip certain system apps
            let skipBundleIDs = [
                "com.apple.dock",
                "com.apple.WindowManager",
                "com.apple.controlcenter",
                "com.apple.notificationcenterui",
                "com.apple.Spotlight",
                "com.apple.SystemUIServer"
            ]
            if skipBundleIDs.contains(bundleID) { continue }
            
            // Use AXUIElement to get all windows for this app
            let appElement = AXUIElementCreateApplication(pid)
            
            var windowsRef: CFTypeRef?
            let result = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef)
            
            if result == .success, let axWindows = windowsRef as? [AXUIElement] {
                for (index, axWindow) in axWindows.enumerated() {
                    // Get window title
                    var titleRef: CFTypeRef?
                    AXUIElementCopyAttributeValue(axWindow, kAXTitleAttribute as CFString, &titleRef)
                    let title = (titleRef as? String) ?? ""
                    
                    // Get window role
                    var roleRef: CFTypeRef?
                    AXUIElementCopyAttributeValue(axWindow, kAXRoleAttribute as CFString, &roleRef)
                    let role = (roleRef as? String) ?? ""
                    
                    guard role == "AXWindow" else { continue }
                    
                    // Check if minimized
                    var minimizedRef: CFTypeRef?
                    AXUIElementCopyAttributeValue(axWindow, kAXMinimizedAttribute as CFString, &minimizedRef)
                    let isMinimized = (minimizedRef as? Bool) ?? false
                    
                    // Get position and size
                    var positionRef: CFTypeRef?
                    var sizeRef: CFTypeRef?
                    AXUIElementCopyAttributeValue(axWindow, kAXPositionAttribute as CFString, &positionRef)
                    AXUIElementCopyAttributeValue(axWindow, kAXSizeAttribute as CFString, &sizeRef)
                    
                    var position = CGPoint.zero
                    var size = CGSize.zero
                    
                    if let positionValue = positionRef {
                        AXValueGetValue(positionValue as! AXValue, .cgPoint, &position)
                    }
                    if let sizeValue = sizeRef {
                        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
                    }
                    
                    // Skip tiny windows unless minimized
                    if size.width < 100 && size.height < 100 && !isMinimized { continue }
                    
                    // Dedupe
                    let windowKey = "\(bundleID):\(title)"
                    if seenWindows.contains(windowKey) && !title.isEmpty { continue }
                    seenWindows.insert(windowKey)
                    
                    // Create a unique window ID
                    let windowID = CGWindowID(pid * 1000 + Int32(index))
                    
                    let displayTitle = title.isEmpty ? (app.localizedName ?? "Untitled Window") : title
                    
                    let windowInfo = WindowInfo(
                        id: windowID,
                        title: displayTitle,
                        appName: app.localizedName ?? "Unknown",
                        appBundleID: bundleID,
                        appIcon: app.icon,
                        ownerPID: pid,
                        bounds: CGRect(origin: position, size: size),
                        thumbnail: nil,
                        assignedShortcut: nil,
                        isMinimized: isMinimized,
                        axElement: axWindow
                    )
                    
                    windowInfos.append(windowInfo)
                    
                    // Group by app
                    let appName = app.localizedName ?? "Unknown"
                    if windowsByApp[appName] == nil {
                        windowsByApp[appName] = []
                    }
                    windowsByApp[appName]?.append(windowInfo)
                }
            }
        }
        
        // Sort by app name, then title
        windowInfos.sort { w1, w2 in
            if w1.appName != w2.appName {
                return w1.appName.localizedCaseInsensitiveCompare(w2.appName) == .orderedAscending
            }
            return w1.title.localizedCaseInsensitiveCompare(w2.title) == .orderedAscending
        }
        
        self.allWindowsByApp = windowsByApp
        self.windows = windowInfos
        
        return windowInfos
    }
    
    /// Capture thumbnails for all windows using ScreenCaptureKit
    @available(macOS 12.3, *)
    func captureAllThumbnails() {
        guard hasScreenRecordingPermission else {
            requestScreenRecordingPermission()
            return
        }
        
        Task {
            do {
                // Get shareable content
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                
                // Create a map of window titles to SCWindow
                var scWindowMap: [String: SCWindow] = [:]
                for scWindow in content.windows {
                    if let title = scWindow.title, !title.isEmpty {
                        let key = "\(scWindow.owningApplication?.bundleIdentifier ?? ""):\(title)"
                        scWindowMap[key] = scWindow
                    }
                }
                
                // Capture thumbnails for each window
                for window in self.windows {
                    let key = "\(window.appBundleID):\(window.title)"
                    if let scWindow = scWindowMap[key] {
                        await self.captureThumbnail(for: window.id, scWindow: scWindow)
                    }
                }
            } catch {
                print("Failed to get shareable content: \(error)")
            }
        }
    }
    
    @available(macOS 12.3, *)
    private func captureThumbnail(for windowID: CGWindowID, scWindow: SCWindow) async {
        // Cancel any existing task for this window
        thumbnailTasks[windowID]?.cancel()
        
        let task = Task {
            do {
                // Create a filter for just this window
                let filter = SCContentFilter(desktopIndependentWindow: scWindow)
                
                // Configure capture
                let config = SCStreamConfiguration()
                config.width = 400
                config.height = 300
                config.scalesToFit = true
                config.showsCursor = false
                
                // Capture the image
                let image = try await SCScreenshotManager.captureImage(
                    contentFilter: filter,
                    configuration: config
                )
                
                // Convert CGImage to NSImage
                let nsImage = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
                
                // Update on main thread
                await MainActor.run {
                    self.thumbnails[windowID] = nsImage
                }
            } catch {
                // Silently fail for individual windows
                print("Failed to capture thumbnail for window \(windowID): \(error)")
            }
        }
        
        thumbnailTasks[windowID] = task
    }
    
    /// Focus a specific window
    func focusWindow(_ window: WindowInfo) {
        if let app = NSRunningApplication(processIdentifier: window.ownerPID) {
            app.activate()
            
            if let axWindow = window.axElement {
                if window.isMinimized {
                    AXUIElementSetAttributeValue(axWindow, kAXMinimizedAttribute as CFString, false as CFTypeRef)
                }
                AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString)
            } else {
                let appElement = AXUIElementCreateApplication(window.ownerPID)
                
                var windowsRef: CFTypeRef?
                let result = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef)
                
                if result == .success, let axWindows = windowsRef as? [AXUIElement] {
                    for axWindow in axWindows {
                        var titleRef: CFTypeRef?
                        AXUIElementCopyAttributeValue(axWindow, kAXTitleAttribute as CFString, &titleRef)
                        
                        if let title = titleRef as? String, title == window.title {
                            AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString)
                            break
                        }
                    }
                }
            }
        }
    }
    
    /// Refresh the window list
    func refresh() {
        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            let windows = self?.fetchAllWindows() ?? []
            DispatchQueue.main.async {
                self?.windows = windows
                // Start capturing thumbnails after windows are loaded
                if #available(macOS 12.3, *) {
                    self?.captureAllThumbnails()
                }
            }
        }
    }
}
