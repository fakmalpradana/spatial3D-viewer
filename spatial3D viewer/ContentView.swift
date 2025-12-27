//
//  ContentView.swift
//  spatial3D viewer
//
//  Created by Fairuz Akmal Pradana on 27/12/25.
//

import SwiftUI
import SceneKit

struct ContentView: View {
    @StateObject private var gisController = GISController()
    
    var body: some View {
    var body: some View {
        ZStack {
            // 3D View Layer
            GISView(controller: gisController)
                .edgesIgnoringSafeArea(.all)
            
            // UI Overlay with Data Import and Attributes
            UIOverlay(controller: gisController)
        }
    }
    }
}

#Preview {
    ContentView()
}
