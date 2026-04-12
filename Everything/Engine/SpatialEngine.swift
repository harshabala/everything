import Foundation
import Metal
import simd

class SpatialEngine {
    struct Cell {
        var objects: [Int]
    }

    enum ObjectType {
        case star
        case planet
        case deepSky
    }

    static let cellSize: Double = 3.086e15

    var gridCells: [SIMD3<Int>: Cell] = [:]
    var allObjects: [(position: SIMD3<Double>, radius: Double, type: ObjectType)] = []

    func insert(position: SIMD3<Double>, radius: Double, type: ObjectType) {
        let index = allObjects.count
        allObjects.append((position: position, radius: radius, type: type))

        let cellKey = gridCoord(for: position)
        if gridCells[cellKey] == nil {
            gridCells[cellKey] = Cell(objects: [])
        }
        gridCells[cellKey]?.objects.append(index)
    }

    func clear() {
        gridCells.removeAll()
        allObjects.removeAll()
    }

    private func gridCoord(for position: SIMD3<Double>) -> SIMD3<Int> {
        SIMD3<Int>(
            Int(floor(position.x / Self.cellSize)),
            Int(floor(position.y / Self.cellSize)),
            Int(floor(position.z / Self.cellSize))
        )
    }

    func objectsInFrustum(frustumPlanes: [SIMD4<Double>], cameraPosition: SIMD3<Double>) -> [Int] {
        var visibleIndices: [Int] = []

        let cameraCell = gridCoord(for: cameraPosition)
        let searchRadius = 20

        for dx in -searchRadius...searchRadius {
            for dy in -searchRadius...searchRadius {
                for dz in -searchRadius...searchRadius {
                    let cellKey = cameraCell &+ SIMD3<Int>(dx, dy, dz)
                    guard let cell = gridCells[cellKey] else { continue }

                    for objectIndex in cell.objects {
                        let obj = allObjects[objectIndex]
                        if isSphereInFrustum(
                            sphereCenter: obj.position,
                            sphereRadius: obj.radius,
                            planes: frustumPlanes
                        ) {
                            visibleIndices.append(objectIndex)
                        }
                    }
                }
            }
        }

        return visibleIndices
    }

    func extractFrustumPlanes(viewProjectionMatrix: float4x4) -> [SIMD4<Double>] {
        let m = viewProjectionMatrix

        let planes: [SIMD4<Double>] = [
            SIMD4<Double>(Double(m.columns.0.x + m.columns.0.w),
                          Double(m.columns.1.x + m.columns.1.w),
                          Double(m.columns.2.x + m.columns.2.w),
                          Double(m.columns.3.x + m.columns.3.w)),
            SIMD4<Double>(Double(-m.columns.0.x + m.columns.0.w),
                          Double(-m.columns.1.x + m.columns.1.w),
                          Double(-m.columns.2.x + m.columns.2.w),
                          Double(-m.columns.3.x + m.columns.3.w)),
            SIMD4<Double>(Double(m.columns.0.y + m.columns.0.w),
                          Double(m.columns.1.y + m.columns.1.w),
                          Double(m.columns.2.y + m.columns.2.w),
                          Double(m.columns.3.y + m.columns.3.w)),
            SIMD4<Double>(Double(-m.columns.0.y + m.columns.0.w),
                          Double(-m.columns.1.y + m.columns.1.w),
                          Double(-m.columns.2.y + m.columns.2.w),
                          Double(-m.columns.3.y + m.columns.3.w)),
            SIMD4<Double>(Double(m.columns.0.z + m.columns.0.w),
                          Double(m.columns.1.z + m.columns.1.w),
                          Double(m.columns.2.z + m.columns.2.w),
                          Double(m.columns.3.z + m.columns.3.w)),
            SIMD4<Double>(Double(-m.columns.0.z + m.columns.0.w),
                          Double(-m.columns.1.z + m.columns.1.w),
                          Double(-m.columns.2.z + m.columns.2.w),
                          Double(-m.columns.3.z + m.columns.3.w))
        ]

        return planes.map { plane in
            let length = sqrt(plane.x * plane.x + plane.y * plane.y + plane.z * plane.z)
            return SIMD4<Double>(plane.x / length, plane.y / length, plane.z / length, plane.w / length)
        }
    }

    func isSphereInFrustum(sphereCenter: SIMD3<Double>, sphereRadius: Double, planes: [SIMD4<Double>]) -> Bool {
        for plane in planes {
            let distance = plane.x * sphereCenter.x + plane.y * sphereCenter.y + plane.z * sphereCenter.z + plane.w
            if distance < -sphereRadius {
                return false
            }
        }
        return true
    }

    func nearestObjects(to position: SIMD3<Double>, maxCount: Int, maxDistance: Double) -> [Int] {
        var distances: [(index: Int, distance: Double)] = []

        let cameraCell = gridCoord(for: position)
        let searchRadius = 10

        for dx in -searchRadius...searchRadius {
            for dy in -searchRadius...searchRadius {
                for dz in -searchRadius...searchRadius {
                    let cellKey = cameraCell &+ SIMD3<Int>(dx, dy, dz)
                    guard let cell = gridCells[cellKey] else { continue }

                    for objectIndex in cell.objects {
                        let obj = allObjects[objectIndex]
                        let dist = simd_distance(position, obj.position)
                        if dist <= maxDistance {
                            distances.append((index: objectIndex, distance: dist))
                        }
                    }
                }
            }
        }

        distances.sort { $0.distance < $1.distance }
        return Array(distances.prefix(maxCount).map { $0.index })
    }

    enum LODTier {
        case near
        case medium
        case far
    }

    static let nearThreshold: Double = 10.0 * 3.086e16
    static let mediumThreshold: Double = 1000.0 * 3.086e16

    func lodTier(for objectDistance: Double) -> LODTier {
        if objectDistance < Self.nearThreshold {
            return .near
        } else if objectDistance < Self.mediumThreshold {
            return .medium
        } else {
            return .far
        }
    }
}