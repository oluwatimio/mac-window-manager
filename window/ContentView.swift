//
//  ContentView.swift
//  window
//
//  Created by timi on 2026-01-30.
//

import SwiftUI

/// Main content view - shown in window picker panel
struct ContentView: View {
    var body: some View {
        WindowPickerView()
    }
}
 
#Preview {
    ContentView()
        .frame(width: 800, height: 500)
        .preferredColorScheme(.dark)
}
