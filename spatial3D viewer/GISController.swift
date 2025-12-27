//
//  GISController.swift
//  spatial3D viewer
//
//  Created by AutoAgent on 27/12/25.
//

import SwiftUI
import SceneKit
import Combine

class GISController: ObservableObject {
    // MARK: - Scene Properties
    var scene: SCNScene
    var cameraNode: SCNNode
    
    // MARK: - Integration
    
    // Basemap toggle
    var basemapNode = BasemapNode()
    
    // MARK: - State
    @Published var selectedFeatureId: String? = nil
    @Published var selectedFeatureAttributes: [String: Any] = [:]
    @Published var isBasemapVisible: Bool = true {
        didSet {
            basemapNode.isHidden = !isBasemapVisible
        }
    }
    
    init() {
        // Initialize Scene
        scene = SCNScene()
        
        // Initialize Camera
        cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.zFar = 50000 // Huge render distance for city scale
        cameraNode.position = SCNVector3(x: 0, y: 500, z: 500) // Initial pos
        cameraNode.eulerAngles = SCNVector3(x: -.pi/4, y: 0, z: 0) // Look down
        
        scene.rootNode.addChildNode(cameraNode)
        
        // Add Ambient Light
        let ambientLight = SCNNode()
        ambientLight.light = SCNLight()
        ambientLight.light?.type = .ambient
        ambientLight.light?.intensity = 800
        scene.rootNode.addChildNode(ambientLight)
        
        // Add Directional Light (Sun)
        let sunLight = SCNNode()
        sunLight.light = SCNLight()
        sunLight.light?.type = .directional
        sunLight.light?.castsShadow = true
        sunLight.eulerAngles = SCNVector3(x: -.pi/2, y: 0, z: 0)
        scene.rootNode.addChildNode(sunLight)
        
        // Add Basemap
        scene.rootNode.addChildNode(basemapNode)
    }

    func loadData(from url: URL) {
        let ext = url.pathExtension.lowercased()
        var node: SCNNode?
        
        print("Loading: \(url.lastPathComponent)")
        
        // Use copy to temp if needed, but for now try direct read
        // SceneKit MDLAsset might need file existence check.
        
        switch ext {
        case "obj":
            node = DataLoader.loadOBJ(url: url)
        case "json":
            // Check if CityJSON or just JSON? assuming CityJSON for .json in this context
            // Ideally peek content
            node = CityJSONLoader.load(url: url)
        case "geojson":
            node = DataLoader.loadGeoJSON(url: url)
        case "gml", "xml":
            node = CityGMLLoader.load(url: url)
        default:
            print("Unknown format: \(ext)")
        }
        
        if let node = node {
            // Auto-center or fly to?
            // If it's the first node, maybe we fly there
            scene.rootNode.addChildNode(node)
            
            // Calculate bounding box to focus camera
            let (min, max) = node.boundingBox
            let center = SCNVector3((min.x + max.x)/2, (min.y + max.y)/2, (min.z + max.z)/2)
            
            // Fly to
            flyTo(position: center)
        }
    }
    
    // MARK: - Interaction
    func handleTap(hitResults: [SCNHitTestResult]) {
        // Reset previous highlight if we stored the node (omitted for brevity)
        
        guard let firstHit = hitResults.first else {
            selectedFeatureId = nil
            selectedFeatureAttributes = [:]
            return
        }
        
        let node = firstHit.node
        // Walk up to find a node with a name or attributes
        // Often the geometry node is a child of the semantic node
        var current: SCNNode? = node
        while current != nil {
            if let name = current?.name, !name.isEmpty, name != "root" {
                selectedFeatureId = name
                if let attrs = current?.value(forKey: "attributes") as? [String: Any] {
                    selectedFeatureAttributes = attrs
                } else {
                    selectedFeatureAttributes = [:]
                }
                
                // Emphasize (simple flash)
                let original = current?.geometry?.firstMaterial?.emission.contents
                let anim = CABasicAnimation(keyPath: "geometry.firstMaterial.emission.contents")
                anim.fromValue = NSColor.yellow
                anim.toValue = original
                anim.duration = 0.5
                current?.addAnimation(anim, forKey: "highlight")
                
                break
            }
            current = current?.parent
        }
    }
    
    // MARK: - Navigation
    func flyTo(position: SCNVector3) {
        let action = SCNAction.move(to: SCNVector3(position.x, position.y + 200, position.z + 200), duration: 1.0)
        action.timingMode = .easeInEaseOut
        cameraNode.runAction(action)
        
        let lookAt = SCNLookAtConstraint(target: nil) // We might want a target node
        // For now, just moving camera
    }
}

// Cross-platform color helper
#if os(iOS)
typealias NSColor = UIColor
#endif
