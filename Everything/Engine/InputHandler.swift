import Foundation
import AppKit
import simd

class InputHandler {
    var pressedKeys: Set<UInt16> = []
    var pressedChars: Set<Character> = []
    var mousePosition: NSPoint = .zero
    var scrollDelta: Float = 0
    var isDragging: Bool = false
    var lastMousePosition: NSPoint = .zero

    var timePaused: Bool = false
    var showLabels: Bool = true
    var showOrbits: Bool = true
    var selectedObjectName: String?
    var selectedObjectPosition: SIMD3<Double>?

    func handleKeyDown(_ event: NSEvent) {
        pressedKeys.insert(event.keyCode)
        if let keyChar = event.charactersIgnoringModifiers?.lowercased().first {
            pressedChars.insert(keyChar)
        }

        switch event.keyCode {
        case 49:
            timePaused.toggle()
        default:
            break
        }

        let keyChar = event.charactersIgnoringModifiers?.lowercased()
        switch keyChar {
        case "l":
            showLabels.toggle()
        case "o":
            showOrbits.toggle()
        case "f":
            if let name = selectedObjectName, let pos = selectedObjectPosition {
                cameraToFlyTo?(name, pos)
            }
        default:
            break
        }
    }

    func handleKeyUp(_ event: NSEvent) {
        pressedKeys.remove(event.keyCode)
        if let keyChar = event.charactersIgnoringModifiers?.lowercased().first {
            pressedChars.remove(keyChar)
        }
    }

    func handleMouseDragged(_ event: NSEvent) {
        isDragging = true
        let newPosition = event.locationInWindow
        let delta = CGPoint(
            x: newPosition.x - lastMousePosition.x,
            y: newPosition.y - lastMousePosition.y
        )
        lastMousePosition = newPosition
        mousePosition = newPosition
        mouseDragDelta = SIMD2<Float>(Float(delta.x), Float(delta.y))
    }

    func handleScrollWheel(_ event: NSEvent) {
        scrollDelta = Float(event.scrollingDeltaY)
    }

    func handleRightClick(_ event: NSEvent) -> NSPoint {
        return event.locationInWindow
    }

    var mouseDragDelta: SIMD2<Float> = .zero

    var cameraToFlyTo: ((String, SIMD3<Double>) -> Void)?

    func update(camera: Camera, deltaTime: Double) {
        var forward: Float = 0
        var right: Float = 0
        var up: Float = 0

        if pressedChars.contains("w") { forward += 1 }
        if pressedChars.contains("s") { forward -= 1 }
        if pressedChars.contains("a") { right -= 1 }
        if pressedChars.contains("d") { right += 1 }
        if pressedChars.contains("q") { up -= 1 }
        if pressedChars.contains("e") { up += 1 }

        if forward != 0 || right != 0 || up != 0 {
            camera.freeFly(forward: forward, right: right, up: up)
        }

        if isDragging && (mouseDragDelta.x != 0 || mouseDragDelta.y != 0) {
            if let targetPos = selectedObjectPosition {
                camera.orbit(around: targetPos, deltaX: mouseDragDelta.x * 0.005, deltaY: mouseDragDelta.y * 0.005)
            } else {
                let yawQuat = Quaternion(angle: mouseDragDelta.x * 0.003, axis: SIMD3<Float>(0, 1, 0))
                let rotMat = camera.orientation.toMatrix()
                let rightDir = SIMD3<Float>(rotMat.columns.0.x, rotMat.columns.0.y, rotMat.columns.0.z)
                let pitchQuat = Quaternion(angle: mouseDragDelta.y * 0.003, axis: rightDir)
                camera.orientation = yawQuat * pitchQuat * camera.orientation
            }
            mouseDragDelta = .zero
        }

        if scrollDelta != 0 {
            camera.zoom(delta: scrollDelta)
            scrollDelta = 0
        }

        isDragging = false
    }
}