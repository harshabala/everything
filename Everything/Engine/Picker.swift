import Foundation
import simd
import CoreGraphics

class ScenePicker {
    struct PickResult {
        let node: SceneNode
        let distance: Double
        let worldPosition: SIMD3<Double>
    }

    func pick(screenPoint: CGPoint, viewSize: CGSize, camera: Camera, sceneGraph: SceneGraph) -> PickResult? {
        let rayDir = camera.rayFromScreenPoint(screenPoint, viewSize: viewSize)
        let rayOrigin = camera.position

        var bestResult: PickResult?
        var bestDist = Double.infinity

        let allNodes = collectNodesWithBodies(sceneGraph.root)

        for node in allNodes {
            let worldPos = node.worldPosition
            let toObject = worldPos - rayOrigin
            let t = dot(toObject, rayDir)
            guard t > 0 else { continue }

            let closestPoint = rayOrigin + rayDir * t
            let distToCenter = length(closestPoint - worldPos)

            let pickRadius = estimatedPickRadius(for: node)
            guard distToCenter <= pickRadius else { continue }

            let distFromCamera = length(worldPos - rayOrigin)
            if distFromCamera < bestDist {
                bestDist = distFromCamera
                bestResult = PickResult(node: node, distance: distFromCamera, worldPosition: worldPos)
            }
        }

        return bestResult
    }

    private func collectNodesWithBodies(_ root: SceneNode) -> [SceneNode] {
        var result: [SceneNode] = []
        func traverse(_ node: SceneNode) {
            if node.celestialBody != nil {
                result.append(node)
            }
            for child in node.children {
                traverse(child)
            }
        }
        traverse(root)
        return result
    }

    private func estimatedPickRadius(for node: SceneNode) -> Double {
        guard let body = node.celestialBody else { return 1e8 }
        let baseRadius = Double(body.radius)
        let dist = length(node.worldPosition)
        let screenSize = max(20.0, baseRadius / max(dist, 1.0) * 500.0)
        return max(baseRadius * 2.0, screenSize)
    }
}

extension Camera {
    func rayFromScreenPoint(_ point: CGPoint, viewSize: CGSize) -> SIMD3<Double> {
        let ndcX = Double(2.0 * Float(point.x) / Float(viewSize.width) - 1.0)
        let ndcY = Double(2.0 * Float(point.y) / Float(viewSize.height) - 1.0)

        let fovRad = Double(fov)
        let tanHalfFOV = tan(fovRad / 2.0)
        let aspectRatio = Double(viewSize.width / viewSize.height)

        let dirCameraSpace = SIMD3<Double>(ndcX * aspectRatio * tanHalfFOV, ndcY * tanHalfFOV, -1.0)

        let rotMat = orientation.toMatrix()
        let r0 = SIMD3<Double>(Double(rotMat.columns.0.x), Double(rotMat.columns.0.y), Double(rotMat.columns.0.z))
        let r1 = SIMD3<Double>(Double(rotMat.columns.1.x), Double(rotMat.columns.1.y), Double(rotMat.columns.1.z))
        let r2 = SIMD3<Double>(Double(rotMat.columns.2.x), Double(rotMat.columns.2.y), Double(rotMat.columns.2.z))

        let worldDir = r0 * dirCameraSpace.x + r1 * dirCameraSpace.y + r2 * dirCameraSpace.z
        return normalize(worldDir)
    }

    func project(_ worldPos: SIMD3<Double>, viewSize: CGSize) -> CGPoint {
        let viewPos = viewMatrix * SIMD4<Float>(Float(worldPos.x), Float(worldPos.y), Float(worldPos.z), 1.0)
        let clipPos = projectionMatrix * viewPos

        guard clipPos.w > 0 else {
            return CGPoint(x: -10000, y: -10000)
        }

        let ndcX = Float(clipPos.x) / Float(clipPos.w)
        let ndcY = Float(clipPos.y) / Float(clipPos.w)

        let screenX = CGFloat((ndcX + 1.0) * 0.5) * viewSize.width
        let screenY = CGFloat((1.0 - ndcY) * 0.5) * viewSize.height

        return CGPoint(x: screenX, y: screenY)
    }
}