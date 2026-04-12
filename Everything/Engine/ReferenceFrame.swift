import Foundation
import simd

final class ReferenceFrameBox {
    var frame: ReferenceFrame
    init(_ frame: ReferenceFrame) { self.frame = frame }
}

struct ReferenceFrame {
    var origin: SIMD3<Double>
    var scale: Double
    var _parentBox: ReferenceFrameBox?

    var parentFrame: ReferenceFrame? {
        get { _parentBox?.frame }
        set { _parentBox = newValue.map { ReferenceFrameBox($0) } }
    }

    func toParent(_ localPos: SIMD3<Double>) -> SIMD3<Double> {
        return origin + localPos * scale
    }

    func fromParent(_ parentPos: SIMD3<Double>) -> SIMD3<Double> {
        return (parentPos - origin) / scale
    }

    static let earthSurface = ReferenceFrame(
        origin: .zero,
        scale: 1.0,
        _parentBox: nil
    )

    static let earthOrbit = ReferenceFrame(
        origin: SIMD3<Double>(1.496e11, 0, 0),
        scale: 1.0,
        _parentBox: nil
    )

    static let solarSystem = ReferenceFrame(
        origin: .zero,
        scale: 1.0,
        _parentBox: nil
    )

    static let localStellar = ReferenceFrame(
        origin: .zero,
        scale: 3.0857e16,
        _parentBox: nil
    )

    static let intergalactic = ReferenceFrame(
        origin: SIMD3<Double>(0, 0, 0),
        scale: 3.086e22,
        _parentBox: nil
    )

    static let galactic = ReferenceFrame(
        origin: SIMD3<Double>(0, 0, 0),
        scale: 3.0857e16,
        _parentBox: nil
    )

    static let cosmic = ReferenceFrame(
        origin: .zero,
        scale: 3.0857e22,
        _parentBox: nil
    )
}