//
//  CoordinateSystem.swift
//  spatial3D viewer
//
//  Created by AutoAgent on 27/12/25.
//

import Foundation
import SceneKit
import CoreLocation

/// Handles conversion between Lat/Lon (WGS84) and Local SceneKit Coordinates (Meters).
/// Uses a floating origin strategy (Reference Point) to avoid floating point precision issues at high coordinates.
struct CoordinateSystem {
    
    // The reference point (anchor) for the scene `(0,0,0)`.
    // The first loaded dataset usually sets this.
    static var referenceCoordinates: CLLocationCoordinate2D?
    
    // Earth radius in meters (approximate)
    private static let earthRadius: Double = 6378137.0
    
    /// Sets the global reference point if not already set.
    static func setReference(lat: Double, lon: Double) {
        if referenceCoordinates == nil {
            referenceCoordinates = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            print("Coordinate System Reference set to: \(lat), \(lon)")
        }
    }
    
    /// Resets information
    static func reset() {
        referenceCoordinates = nil
    }
    
    /// Converts a WGS84 Lat/Lon to a local SCNVector3 (x: East, y: Up, z: North/South)
    /// Note: In SceneKit, Y is usually UP.
    /// Standard mapping here:
    /// X = East (Longitude delta)
    /// Z = South (Latitude delta, flipped because +Z is out of screen/towards viewer in some contexts, but usually typically -Z is North)
    /// For map alignment: 
    /// X+ is East
    /// Z- is North (Standard 3D graphics)
    /// Y+ is Altitude
    static func toLocal(lat: Double, lon: Double, alt: Double = 0) -> SCNVector3 {
        guard let ref = referenceCoordinates else {
            // If no reference is set, treat this point as 0,0,0 and set it as reference
            setReference(lat: lat, lon: lon)
            return SCNVector3(0, alt, 0)
        }
        
        let dLat = lat - ref.latitude
        let dLon = lon - ref.longitude
        
        let centerLatRad = ref.latitude * .pi / 180.0
        
        // Meters per degree latitude
        let metersPerLat = 111132.92 - 559.82 * cos(2 * centerLatRad) + 1.175 * cos(4 * centerLatRad)
        
        // Meters per degree longitude
        let metersPerLon = 111412.84 * cos(centerLatRad) - 93.5 * cos(3 * centerLatRad)
        
        let x = dLon * metersPerLon
        let z = -dLat * metersPerLat // Flattened map: North is -Z
        
        return SCNVector3(Float(x), Float(alt), Float(z))
    }
}
