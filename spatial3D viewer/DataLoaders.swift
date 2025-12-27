//
//  DataLoaders.swift
//  spatial3D viewer
//
//  Created by AutoAgent on 27/12/25.
//

import Foundation
import SceneKit
import ModelIO
import SceneKit.ModelIO
import MapKit

enum FileType: String {
    case obj
    case geojson
    case cityjson
    case citygml
    case unknown
}

class DataLoader {
    
    // MARK: - OBJ Loading
    static func loadOBJ(url: URL) -> SCNNode? {
        // ModelIO allows easy OBJ loading
        let asset = MDLAsset(url: url)
        // Ensure normals are generated for good lighting
        // asset.loadTextures() // If mtl exists
        
        let node = SCNNode(mdlObject: asset.object(at: 0))
        
        // OBJ usually doesn't have georeferencing inside, so it will spawn at 0,0,0 or its local origin.
        // In a real scenario, we might need a sidecar metadata file for positioning.
        // For this viewer, we assume the user might manually place it or it's pre-aligned.
        // OR we try to read comments if custom format. 
        // We act blind here: just load the geometry.
        
        node.name = url.lastPathComponent
        
        // Auto-scale to visible size if too massive/tiny? 
        // Better leave as is for fidelity.
        
        // Attributes: OBJ has none, but we can assign filename
        node.setValue(["source": url.lastPathComponent], forKey: "attributes")
        
        return node
    }
    
    // MARK: - GeoJSON Loading
    static func loadGeoJSON(url: URL) -> SCNNode? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        
        // Using MKGeoJSONDecoder for parsing logic, but we need raw geometry access
        // MapKit is great but 3D extrusion needs manual path handling.
        
        // Let's decode to a generic structure to extract attributes and geometry
        let decoder = MKGeoJSONDecoder()
        
        let rootNode = SCNNode()
        rootNode.name = url.lastPathComponent
        
        if let features = try? decoder.decode(data) {
            for (index, object) in features.enumerated() {
                if let feature = object as? MKGeoJSONFeature {
                    // Geometry
                    if let geometry = feature.geometry.first {
                        let featureNode = processGeometry(geometry, index: index)
                        
                        // Attributes
                        if let properties = feature.properties,
                           let json = try? JSONSerialization.jsonObject(with: properties, options: []) as? [String: Any] {
                            featureNode.setValue(json, forKey: "attributes")
                            // Also set name if available
                            if let name = json["name"] as? String {
                                featureNode.name = name
                            } else {
                                featureNode.name = "Feature \(index)"
                            }
                        }
                        
                        rootNode.addChildNode(featureNode)
                    }
                }
            }
        }
        
        return rootNode
    }
    
    private static func processGeometry(_ geometry: MKShape, index: Int) -> SCNNode {
        let node = SCNNode()
        
        if let polygon = geometry as? MKPolygon {
            // Extrude Polygon
            // GeoJSON usually gives coordinates in Lat/Lon.
            // We need to convert these using CoordinateSystem.
            
            // Outer Ring
            let path = UIBezierPath()
            let coords = polygon.points() // These are MKMapPoints (planar projection)
            let count = polygon.pointCount
            
            // We need to convert MKMapPoint back to Coordinate -> Local
            // Or simpler: use polygon.coordinate (center) and relative points?
            // Let's iterate coordinates directly for precision relative to anchor
            
            // Accessing raw coordinates from MKPolygon is tricky in Swift without direct buffer access sometimes
            // But we can use `coordinates` property if available, or just convert map points.
            
            // Re-implementing coordinate extraction
            let points = polygon.points()
            var localPoints: [CGPoint] = []
            
            // We take the first point as the local origin for this shape's drawing path
            // to avoid huge numbers in UIBezierPath (CoreGraphics limits)
            // But SceneKit needs world positions.
            // Better strategy:
            // 1. Convert all vertices to SCNVector3 (Local World Space)
            // 2. Compute center of these points.
            // 3. Create BezierPath relative to (0,0) (Center).
            // 4. Place Node at Center.
            
            // MapKit points are projected. Let's use raw coordinates if possible.
            // But generic MKShape wrapping is opaque.
            // Let's trust MKMapPoint -> Coordinate
            
            var vectors: [SCNVector3] = []
            
            let unsafePoints = UnsafeBufferPointer(start: points, count: count)
            for mapPoint in unsafePoints {
                let coord = mapPoint.coordinate
                let vec = CoordinateSystem.toLocal(lat: coord.latitude, lon: coord.longitude)
                vectors.append(vec)
            }
            
            guard !vectors.isEmpty else { return node }
            
            // Calculate center
            let avgX = vectors.map { $0.x }.reduce(0, +) / Float(count)
            let avgZ = vectors.map { $0.z }.reduce(0, +) / Float(count)
            let center = SCNVector3(avgX, 0, avgZ) // Y is 0 for ground
            
            // Create Path relative to center
            if count > 0 {
                let p0 = vectors[0]
                path.move(to: CGPoint(x: CGFloat(p0.x - center.x), y: CGFloat(p0.z - center.z))) // Note: Z mapped to Y in 2D path
                
                for i in 1..<count {
                    let p = vectors[i]
                    path.addLine(to: CGPoint(x: CGFloat(p.x - center.x), y: CGFloat(p.z - center.z)))
                }
                path.close()
            }
            
            // Extrude
            let shape = SCNShape(path: path, extrusionDepth: 20.0) // Default height 20m if not specified
            shape.firstMaterial?.diffuse.contents = NSColor.orange.withAlphaComponent(0.8)
            
            let geomNode = SCNNode(geometry: shape)
            // SCNShape extrudes along Z axis of local space.
            // We drew on XY plane of BezierPath.
            // So geometry is standing up? No, SCNShape extrudes in Z. Path is XY.
            // We mapped geospatial X -> Path X, geospatial Z -> Path Y.
            // So Result: Width is X, Height is Geo-Z. Extrusion is local Z.
            // We need to rotate it so "Extrusion" (Height) is Y-up.
            // Path X (East) -> Node X
            // Path Y (North) -> Node -Z
            
            // By default SCNShape:
            // Path X -> Node X
            // Path Y -> Node Y
            // Extrusion -> Node Z
            
            // We want:
            // Path X -> East (X)
            // Path Y -> North (-Z)
            // Extrusion -> Up (Y)
            
            // So we need to rotate -90 around X axis to bring Extrusion (Z) to Up (Y)
            geomNode.eulerAngles.x = -.pi / 2
            
            node.addChildNode(geomNode)
            node.position = center
            
        } else if let multiPoly = geometry as? MKMultiPolygon {
            for poly in multiPoly.polygons {
                let child = processGeometry(poly, index: index)
                node.addChildNode(child)
            }
        }
        
        return node
    }
}

// Helper for Bezier Path cross-platform
#if os(macOS)
import AppKit
typealias UIBezierPath = NSBezierPath
extension NSBezierPath {
    convenience init(roundedRect rect: CGRect, cornerRadius: CGFloat) {
        self.init(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
    }
    func addLine(to point: CGPoint) {
        self.line(to: point)
    }
    // close() is close() in macOS
}
#else
import UIKit
#endif
