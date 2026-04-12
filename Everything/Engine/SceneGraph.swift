import Foundation
import simd

class SceneNode {
    var id: String
    var name: String
    var position: SIMD3<Double>
    var orientation: Quaternion
    var scale: Float
    var children: [SceneNode]
    weak var parent: SceneNode?
    var celestialBody: CelestialBodyDataSwift?
    var referenceFrame: ReferenceFrame

    init(name: String,
         position: SIMD3<Double> = .zero,
         orientation: Quaternion = Quaternion(),
         scale: Float = 1.0,
         referenceFrame: ReferenceFrame = .solarSystem) {
        self.id = UUID().uuidString
        self.name = name
        self.position = position
        self.orientation = orientation
        self.scale = scale
        self.children = []
        self.referenceFrame = referenceFrame
    }

    var worldPosition: SIMD3<Double> {
        let parentWorld = parent?.worldPosition ?? .zero
        let parentFrame = parent?.referenceFrame
        if let pf = parentFrame {
            return pf.toParent(position) + parentWorld
        }
        return position + parentWorld
    }

    func addChild(_ node: SceneNode) {
        node.parent = self
        children.append(node)
    }

    func removeChild(named name: String) {
        if let idx = children.firstIndex(where: { $0.name == name }) {
            children[idx].parent = nil
            children.remove(at: idx)
        }
    }
}

class SceneGraph {
    var root: SceneNode

    init() {
        root = SceneNode(name: "Universe", referenceFrame: .cosmic)
    }

    func findNode(named name: String) -> SceneNode? {
        return searchNode(root, name: name)
    }

    private func searchNode(_ node: SceneNode, name: String) -> SceneNode? {
        if node.name == name { return node }
        for child in node.children {
            if let found = searchNode(child, name: name) {
                return found
            }
        }
        return nil
    }

    func nodesInFrustum(camera: Camera) -> [SceneNode] {
        var result: [SceneNode] = []
        let viewMatrix = camera.viewMatrix
        let projMatrix = camera.projectionMatrix
        let vpMatrix = projMatrix * viewMatrix

        collectNodesInFrustum(root, vpMatrix: vpMatrix, result: &result)
        return result
    }

    private func collectNodesInFrustum(_ node: SceneNode, vpMatrix: float4x4, result: inout [SceneNode]) {
        let worldPos = SIMD4<Float>(Float(node.worldPosition.x), Float(node.worldPosition.y), Float(node.worldPosition.z), 1.0)
        let clipPos = vpMatrix * worldPos
        let w = clipPos.w

        if w > 0 {
            let clipX = clipPos.x / w
            let clipY = clipPos.y / w
            let clipZ = clipPos.z / w

            if abs(clipX) <= 1.0 + 2.0 && abs(clipY) <= 1.0 + 2.0 && clipZ >= -1.0 && clipZ <= 1.0 {
                if node.celestialBody != nil {
                    result.append(node)
                }
            }
        }

        for child in node.children {
            collectNodesInFrustum(child, vpMatrix: vpMatrix, result: &result)
        }
    }

    func nearestNode(to position: SIMD3<Double>) -> SceneNode? {
        var nearest: SceneNode?
        var nearestDist: Double = .infinity
        findNearest(root, to: position, nearest: &nearest, nearestDist: &nearestDist)
        return nearest
    }

    private func findNearest(_ node: SceneNode, to position: SIMD3<Double>, nearest: inout SceneNode?, nearestDist: inout Double) {
        guard node.celestialBody != nil else {
            for child in node.children {
                findNearest(child, to: position, nearest: &nearest, nearestDist: &nearestDist)
            }
            return
        }

        let dist = length(node.worldPosition - position)
        if dist < nearestDist {
            nearestDist = dist
            nearest = node
        }

        for child in node.children {
            findNearest(child, to: position, nearest: &nearest, nearestDist: &nearestDist)
        }
    }
}