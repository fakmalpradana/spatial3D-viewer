//
//  UIOverlay.swift
//  spatial3D viewer
//
//  Created by AutoAgent on 27/12/25.
//

import SwiftUI
import UniformTypeIdentifiers

struct UIOverlay: View {
    @ObservedObject var controller: GISController
    
    @State private var isImporterPresented = false
    
    var body: some View {
        VStack {
            HStack {
                Text("Spatial 3D Viewer")
                    .font(.headline)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.6)))
                
                Spacer()
                
                // Basemap Picker
                Picker("Basemap", selection: $controller.isBasemapVisible) {
                    Text("Map").tag(true)
                    Text("None").tag(false)
                }
                .pickerStyle(.segmented)
                .frame(width: 120)
                .background(Color.white.opacity(0.8))
                .cornerRadius(8)
                .padding()
                
                // Load Data Button
                Button(action: {
                    isImporterPresented = true
                }) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title)
                        .foregroundColor(.blue)
                }
                .padding()
            }
            
            Spacer()
            
            // Attribute Panel
            if let selectedId = controller.selectedFeatureId {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Selected Feature")
                            .font(.headline)
                        Spacer()
                        Button(action: { controller.selectedFeatureId = nil }) {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.gray)
                        }
                    }
                    Divider().background(Color.gray)
                    
                    Text("ID: \(selectedId)")
                        .bold()
                    
                    if !controller.selectedFeatureAttributes.isEmpty {
                        ForEach(controller.selectedFeatureAttributes.keys.sorted(), id: \.self) { key in
                            HStack(alignment: .top) {
                                Text("\(key):")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                                Spacer()
                                Text("\(String(describing: controller.selectedFeatureAttributes[key] ?? ""))")
                                    .font(.caption)
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                    } else {
                        Text("No attributes available")
                            .font(.caption)
                            .italic()
                    }
                }
                .padding()
                .frame(maxWidth: 300)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.8)))
                .foregroundColor(.white)
                .padding()
                .transition(.move(edge: .bottom))
            }
        }
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [UTType.item], // Broad permission, filters in logic
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                for url in urls {
                    // Security scope for macOS
                    guard url.startAccessingSecurityScopedResource() else { continue }
                    defer { url.stopAccessingSecurityScopedResource() }
                    
                    controller.loadData(from: url)
                }
            case .failure(let error):
                print("Import failure: \(error.localizedDescription)")
            }
        }
    }
}
