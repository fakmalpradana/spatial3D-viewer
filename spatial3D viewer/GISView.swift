//
//  GISView.swift
//  spatial3D viewer
//
//  Created by AutoAgent on 27/12/25.
//

import SwiftUI
import SceneKit

#if os(iOS)
typealias PlatformViewRepresentable = UIViewRepresentable
#elseif os(macOS)
typealias PlatformViewRepresentable = NSViewRepresentable
#endif

struct GISView: PlatformViewRepresentable {
    @ObservedObject var controller: GISController
    
    #if os(iOS)
    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        setupView(view, context: context)
        return view
    }
    
    func updateUIView(_ uiView: SCNView, context: Context) {
        // Update logic if needed
    }
    #elseif os(macOS)
    func makeNSView(context: Context) -> SCNView {
        let view = SCNView()
        setupView(view, context: context)
        return view
    }
    
    func updateNSView(_ nsView: SCNView, context: Context) {
        // Update logic
    }
    #endif
    
    private func setupView(_ view: SCNView, context: Context) {
        view.scene = controller.scene
        view.allowsCameraControl = true // Default manipulation
        view.autoenablesDefaultLighting = false // We added our own lights
        view.backgroundColor = .black
        view.pointOfView = controller.cameraNode
        
        // Add Tap Gesture
        #if os(iOS)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        view.addGestureRecognizer(tap)
        #elseif os(macOS)
        let click = NSClickGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleClick(_:)))
        view.addGestureRecognizer(click)
        #endif
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller)
    }
    
    class Coordinator: NSObject {
        var controller: GISController
        
        init(controller: GISController) {
            self.controller = controller
        }
        
        #if os(iOS)
        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let scnView = gesture.view as? SCNView else { return }
            let p = gesture.location(in: scnView)
            let hits = scnView.hitTest(p, options: [:])
            controller.handleTap(hitResults: hits)
        }
        #elseif os(macOS)
        @objc func handleClick(_ gesture: NSClickGestureRecognizer) {
            guard let scnView = gesture.view as? SCNView else { return }
            let p = gesture.location(in: scnView)
            let hits = scnView.hitTest(p, options: [:])
            controller.handleTap(hitResults: hits)
        }
        #endif
    }
}
