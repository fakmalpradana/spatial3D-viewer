//
//  BasemapNode.swift
//  spatial3D viewer
//
//  Created by AutoAgent on 27/12/25.
//

import SceneKit

class BasemapNode: SCNNode {
    
    enum BasemapType {
        case street // OpenStreetMap
        case satellite // Google/Esri Satellite
        case grid // Debug
    }
    
    private var currentType: BasemapType = .grid
    
    override init() {
        super.init()
        setup()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setup() {
        // Create a large ground plane
        // Size: 10km x 10km for now
        let geometry = SCNPlane(width: 10000, height: 10000)
        geometry.widthSegmentCount = 20
        geometry.heightSegmentCount = 20
        self.geometry = geometry
        
        // Rotate to be horizontal (XZ plane)
        self.eulerAngles.x = -.pi / 2
        
        // Apply default material
        updateMaterial(type: .street)
    }
    
    func updateMaterial(type: BasemapType) {
        self.currentType = type
        guard let material = geometry?.firstMaterial else { return }
        
        switch type {
        case .grid:
            material.diffuse.contents = NSColor.darkGray
            material.isDoubleSided = true
            
        case .street:
            // Placeholder for OSM
            // In a real implementation we would use a shader or a tile system node
            // For now, let's use a solid color representing a map background
            material.diffuse.contents = NSColor(red: 0.9, green: 0.9, blue: 0.85, alpha: 1.0)
            
        case .satellite:
             material.diffuse.contents = NSColor(red: 0.1, green: 0.2, blue: 0.1, alpha: 1.0)
        }
    }
    
    // Future: Implement a Tile System
    // This would require calculating which tiles cover the visible area
    // and loading textures dynamically.
    // For this prototype, we stick to a simple plane.
}
