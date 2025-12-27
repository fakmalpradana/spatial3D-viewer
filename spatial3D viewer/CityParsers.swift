//
//  CityParsers.swift
//  spatial3D viewer
//
//  Created by AutoAgent on 27/12/25.
//

import Foundation
import SceneKit

// MARK: - CityJSON Structures
struct CityJSON: Codable {
    let type: String
    let version: String
    let CityObjects: [String: CityObject]
    let vertices: [[Double]] // [x, y, z]
    // Transform is optional but commonly used for compression
    let transform: Transform?
    
    struct Transform: Codable {
        let scale: [Double]
        let translate: [Double]
    }
}

struct CityObject: Codable {
    let type: String
    let geometry: [CityGeometry]?
    let attributes: [String: AnyCodable]? // flexible attributes
}

struct CityGeometry: Codable {
    let type: String
    let boundaries: [[[[Int]]]] // MultiSurface/Solid: shell -> face -> ring -> vertex_index
    // Note: boundaries structure varies by Lod/Type. 
    // Solid: [ [ [v1, v2, v3] ] ]
    // MultiSurface: [ [ [v1, v2, v3] ] ]
    // We simplify for the prototype assuming basic Solid/MultiSurface structure
    
    // For Codable to handle varied nesting, we might need manual decoding.
    // However, [ [ [ [Int] ] ] ] covers Solid.
    // MultiSurface is [ [ [Int] ] ].
    // We will parse 'boundaries' as generic JSON array if strict typing fails, or assume Solid depth for now.
    // Just handling 'Solid' which is common for Buildings.
}

// Wrapper for Any Codable handling
struct AnyCodable: Codable {
    var value: Any

    init(_ value: Any) { self.value = value }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let x = try? container.decode(Int.self) { value = x }
        else if let x = try? container.decode(Double.self) { value = x }
        else if let x = try? container.decode(String.self) { value = x }
        else if let x = try? container.decode(Bool.self) { value = x }
        else { value = "" }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let x = value as? Int { try container.encode(x) }
        else if let x = value as? Double { try container.encode(x) }
        else if let x = value as? String { try container.encode(x) }
        else if let x = value as? Bool { try container.encode(x) }
    }
}


class CityJSONLoader {
    static func load(url: URL) -> SCNNode? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        
        let decoder = JSONDecoder()
        
        // Custom decoding to safely handle optional attributes is needed, but let's try standard.
        // For simplicity in this demo, we assume the JSON structure matches our Struct.
        // If 'boundaries' is heterogeneous, this might fail.
        // Let's implement a manual parse or a simplified logic.
        
        do {
            // Decoding 'boundaries' is the hardest part of CityJSON in Swift Codable due to varying nesting.
            // We'll skip complex Codable for Geometry and use JSONSerialization for flexibility.
            let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
            guard let json = json else { return nil }
            
            // Extract Vertices
            guard let verticesRaw = json["vertices"] as? [[Double]] else { return nil }
            
            // Check Transform
            var verts: [SCNVector3] = []
            if let transform = json["transform"] as? [String: Any],
               let scale = transform["scale"] as? [Double],
               let translate = transform["translate"] as? [Double] {
                
                for v in verticesRaw {
                    let rx = v[0] * scale[0] + translate[0]
                    let ry = v[1] * scale[1] + translate[1]
                    let rz = v[2] * scale[2] + translate[2]
                    // Convert to Local (using CoordinateSystem if these are Lat/Lon/Alt?)
                    // CityJSON usually uses local CRS or EPSG. 
                    // If it's EPSG, we need to know WHICH one. 
                    // Assuming raw meters for the viewer (Common in CityJSON exports).
                    // Or if they are Lat/Lon, we use CoordinateSystem.
                    // For safety, let's treat X,Y as Map Plane coordinates.
                    
                    // Note: CityJSON standard: Vertex order varies (X, Y, Z).
                    // Usually mapping: X->East, Y->North, Z->Up.
                    // SceneKit: X->East, Y->Up, Z->South. 
                    // So we Map: CJ.X -> SK.X, CJ.Z -> SK.Y, CJ.Y -> SK.(-Z)
                    
                    verts.append(SCNVector3(Float(rx), Float(rz), Float(-ry)))
                }
            } else {
                for v in verticesRaw {
                     verts.append(SCNVector3(Float(v[0]), Float(v[2]), Float(-v[1]))) // Swap Y/Z
                }
            }
            
            let rootNode = SCNNode()
            rootNode.name = url.lastPathComponent
            
            if let objects = json["CityObjects"] as? [String: [String: Any]] {
                for (id, obj) in objects {
                    // Geometry
                    let node = SCNNode()
                    node.name = id
                    node.setValue(obj["attributes"], forKey: "attributes") // Store attributes
                    
                    if let geoms = obj["geometry"] as? [[String: Any]] {
                        for geom in geoms {
                            if let boundaries = geom["boundaries"] as? [Any] {
                                // Parse recursive boundaries
                                // Simplest case: Solid -> Shell -> Face -> Ring -> Index
                                // Or MultiSurface -> Face -> Ring -> Index
                                parseBoundaries(boundaries, vertices: verts, into: node)
                            }
                        }
                    }
                    rootNode.addChildNode(node)
                }
            }
            
            return rootNode
            
        } catch {
            print("CityJSON Error: \(error)")
            return nil
        }
    }
    
    // Recursive boundary parser to find faces (arrays of indices)
    private static func parseBoundaries(_ boundaries: [Any], vertices: [SCNVector3], into node: SCNNode) {
        // We detect depth by checking type of first element
        guard !boundaries.isEmpty else { return }
        
        if let first = boundaries.first as? Int {
            // This is a Ring (array of indices) [1, 2, 3] - unlikely to be called directly from top level usually
            buildFace(indices: boundaries.compactMap { $0 as? Int }, vertices: vertices, into: node)
        } else if let sub = boundaries.first as? [Any] {
             // Deeper nesting
             // If sub is [Int], then 'boundaries' is [Ring, Ring] (Face)
             if let _ = sub.first as? Int {
                 // First ring is exterior, others holes. Scenekit handles holes via GeometryElement, 
                 // but SCNGeometry usually wants triangles. 
                 // We will create raw polygon for simplicity or triangulation.
                 // For this viewer, we just take the first ring (exterior) to display shape.
                 let exteriorRing = sub.compactMap { $0 as? Int }
                 buildFace(indices: exteriorRing, vertices: vertices, into: node)
             } else {
                 // Even deeper (Solid -> Shell -> Face)
                 for item in boundaries {
                     if let arr = item as? [Any] {
                         parseBoundaries(arr, vertices: vertices, into: node)
                     }
                 }
             }
        }
    }
    
    private static func buildFace(indices: [Int], vertices: [SCNVector3], into node: SCNNode) {
        guard indices.count >= 3 else { return }
        
        var faceVerts: [SCNVector3] = []
        for idx in indices {
            if idx < vertices.count {
                faceVerts.append(vertices[idx])
            }
        }
        
        // Create Polygon
        let src = SCNGeometrySource(vertices: faceVerts)
        // Indices: 0, 1, 2, ...
        // We need to triangulate. 
        // Simple Fan Triangulation (assuming convex faces mostly) or use raw Layout.
        // SCNGeometryElement(indices: primitiveType: .fpolygon) is NOT available directly.
        // We use .polygon if using ModelIO or specialized builders.
        // Standard SCNGeometryElement supports .polygon count is needed.
        
        // Easier: Create SCNGeometryElement with Type .polygon
        // But indices buffer needs to follow specific format (Count, i0, i1...) or just polygon.
        // Actually, SceneKit handles .polygon but requires `primitiveCount`.
        // Let's try simple triangulation for convex: (0, 1, 2), (0, 2, 3)...
        
        var triIndices: [Int32] = []
        for i in 1..<faceVerts.count-1 {
            triIndices.append(0)
            triIndices.append(Int32(i))
            triIndices.append(Int32(i+1))
        }
        
        let element = SCNGeometryElement(indices: triIndices, primitiveType: .triangles)
        let geom = SCNGeometry(sources: [src], elements: [element])
        
        // Color
        let mat = SCNMaterial()
        mat.diffuse.contents = NSColor.gray
        mat.isDoubleSided = true
        geom.materials = [mat]
        
        let faceNode = SCNNode(geometry: geom)
        node.addChildNode(faceNode)
    }
}

// MARK: - CityGML Loader (Simplified XML)
class CityGMLLoader: NSObject, XMLParserDelegate {
    
    private var rootNode: SCNNode
    private var currentNode: SCNNode?
    private var currentString: String = ""
    private var inPosList = false
    private var currentAttributes: [String: Any] = [:]
    
    // Quick parsing state
    private var elementStack: [String] = []
    
    static func load(url: URL) -> SCNNode? {
        guard let parser = XMLParser(contentsOf: url) else { return nil }
        let loader = CityGMLLoader()
        parser.delegate = loader
        if parser.parse() {
            return loader.rootNode
        }
        return nil
    }
    
    override init() {
        rootNode = SCNNode()
        super.init()
    }
    
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        elementStack.append(elementName)
        currentString = ""
        
        if elementName.contains("Building") || elementName.contains("CityObjectMember") {
            let node = SCNNode()
            if let id = attributeDict["gml:id"] {
                node.name = id
            } else {
                node.name = "Object_\(rootNode.childNodes.count)"
            }
            currentNode = node
            rootNode.addChildNode(node)
        }
        
        if elementName == "gml:posList" {
            inPosList = true
        }
    }
    
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inPosList {
            currentString += string
        }
    }
    
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        elementStack.removeLast()
        
        if elementName == "gml:posList" {
            inPosList = false
            processPosList(currentString)
        }
        
        // If we are closing a building, reset current
        if elementName.contains("Building") {
            // Apply collected attributes?
            currentNode = nil
        }
    }
    
    private func processPosList(_ string: String) {
        guard let node = currentNode else { return }
        
        // Format: X Y Z X Y Z ...
        let coords = string.components(separatedBy: .whitespacesAndNewlines).compactMap { Double($0) }
        guard coords.count >= 9 else { return } // At least one triangle (3 * 3)
        
        var vectors: [SCNVector3] = []
        for i in stride(from: 0, to: coords.count, by: 3) {
            if i+2 < coords.count {
                let x = coords[i]
                let y = coords[i+1]
                let z = coords[i+2]
                
                // Coordinate Conversion Logic
                // We use a heuristic: if values are small (within Lat/Lon range), treat as WGS84.
                // Otherwise treat as Projected (Meters).
                
                var vec: SCNVector3
                
                if abs(x) <= 180.0 && abs(y) <= 90.0 {
                    // Assume Lat/Lon/Alt
                    // Note: CityGML often uses Lat/Lon/Alt OR Y/X/Z depending on CRS
                    // We assume X=Lon, Y=Lat, Z=Alt standard if geographic
                     vec = CoordinateSystem.toLocal(lat: y, lon: x, alt: z)
                } else {
                    // Projected coordinates (Meters)
                    // We still want to center them relative to the scene reference to avoid float jitter
                    if CoordinateSystem.referenceCoordinates == nil {
                        // If this is the FIRST data loaded, we might want to carry over existing behavior,
                        // but since we don't know the Lat/Lon of this projected point easily without CRS,
                        // we just act locally.
                        // OR: We treat this as the local origin (0,0,0)
                        
                        // Current simplified approach: Just use raw relative to the first point of this geometry?
                        // No, that breaks multi-building alignment.
                        
                        // Let's just create points. If they are huge, SceneKit might jitter.
                        // For a robust viewer, we'd need a "World Origin" offset vector.
                        
                        // For this prototype, we pass raw, but swap axes implementation
                        // GML: X(East), Y(North), Z(Up)
                        // SCN: X(East), Y(Up), Z(-North)
                        vec = SCNVector3(Float(x), Float(z), Float(-y))
                    } else {
                        // If we already have a Lat/Lon reference, we can't easily mix Projected without knowing the projection.
                        // We will just assume they are consistent with whatever system is in use or independent.
                         vec = SCNVector3(Float(x), Float(z), Float(-y))
                    }
                }
                
                // If pure Lat/Lon was used, toLocal handles axes. 
                // If projected was used, we manually did.
                
                vectors.append(vec)
            }
        }
        
        let src = SCNGeometrySource(vertices: vectors)
        
        // Triangulate
        var indices: [Int32] = []
        for i in 1..<vectors.count-1 {
            indices.append(0)
            indices.append(Int32(i))
            indices.append(Int32(i+1))
        }
        
        let el = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geom = SCNGeometry(sources: [src], elements: [el])
        geom.firstMaterial?.diffuse.contents = NSColor.brown
        geom.firstMaterial?.isDoubleSided = true
        
        let polyNode = SCNNode(geometry: geom)
        node.addChildNode(polyNode)
    }
}
