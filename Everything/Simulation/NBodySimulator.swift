import Foundation
import simd

struct SimBody {
    let id: UUID
    var name: String
    var mass: Double
    var radius: Double
    var position: SIMD3<Double>
    var velocity: SIMD3<Double>
    var acceleration: SIMD3<Double>
    var isInjected: Bool
    var trailPositions: [SIMD3<Double>]
    var color: SIMD4<Float>
    var bodyType: BodyType
}

class NBodySimulator: ObservableObject {
    @Published var bodies: [SimBody] = []
    var isRunning: Bool = false
    var totalEnergy: Double = 0.0
    var centerOfMass: SIMD3<Double> = .zero
    
    let G: Double = 6.674e-11
    let softening: Double = 1000.0 // prevent singularity blowup
    
    func step(dt: Double) {
        guard !bodies.isEmpty else { return }
        
        let a_old = computeAccelerations()
        
        for i in 0..<bodies.count {
            bodies[i].position += bodies[i].velocity * dt + 0.5 * a_old[i] * dt * dt
            
            // Append trails
            if bodies[i].trailPositions.count > 500 {
                bodies[i].trailPositions.removeFirst()
            }
            bodies[i].trailPositions.append(bodies[i].position)
        }
        
        let a_new = computeAccelerations()
        
        for i in 0..<bodies.count {
            bodies[i].velocity += 0.5 * (a_old[i] + a_new[i]) * dt
            bodies[i].acceleration = a_new[i]
        }
        
        totalEnergy = computeTotalEnergy()
        computeCenterOfMass()
    }
    
    private func computeAccelerations() -> [SIMD3<Double>] {
        var acc = [SIMD3<Double>](repeating: .zero, count: bodies.count)
        for i in 0..<bodies.count {
            for j in (i+1)..<bodies.count {
                let dp = bodies[j].position - bodies[i].position
                let distSq = dot(dp, dp) + softening * softening
                let dist = sqrt(distSq)
                
                let f_mag = G / (distSq * dist)
                let f_ij = dp * f_mag
                
                acc[i] += f_ij * bodies[j].mass
                acc[j] -= f_ij * bodies[i].mass
            }
        }
        return acc
    }
    
    func adaptiveStep(maxAcceleration: Double) -> Double {
        guard maxAcceleration > 0 else { return 86400.0 }
        let dt = 0.01 * sqrt(softening / maxAcceleration)
        return max(0.1, min(dt, 86400.0))
    }
    
    func addBody(name: String, mass: Double, radius: Double, position: SIMD3<Double>, velocity: SIMD3<Double>, color: SIMD4<Float>) -> UUID {
        let id = UUID()
        let body = SimBody(id: id, name: name, mass: mass, radius: radius, position: position, velocity: velocity, acceleration: .zero, isInjected: true, trailPositions: [], color: color, bodyType: .asteroid)
        bodies.append(body)
        return id
    }
    
    func removeBody(id: UUID) {
        bodies.removeAll { $0.id == id }
    }
    
    func setInitialSolarSystem(from catalog: SolarSystemCatalog, at date: Date, using ephemeris: JPLEphemeris?) {
        bodies.removeAll()
        
        let jd = (date.timeIntervalSince1970 / 86400.0) + 2440587.5
        let orbit = KeplerianOrbit()
        
        let planetNames = ["Mercury", "Venus", "Earth", "Mars", "Jupiter", "Saturn", "Uranus", "Neptune"]
        let fallbackMasses: [String: Double] = [
            "Mercury": 3.301e23, "Venus": 4.867e24, "Earth": 5.972e24, "Mars": 6.417e23,
            "Jupiter": 1.898e27, "Saturn": 5.683e26, "Uranus": 8.681e25, "Neptune": 1.024e26
        ]
        
        let colors: [String: SIMD4<Float>] = [
            "Mercury": SIMD4<Float>(0.7, 0.7, 0.7, 1.0),
            "Venus": SIMD4<Float>(0.9, 0.8, 0.6, 1.0),
            "Earth": SIMD4<Float>(0.2, 0.5, 1.0, 1.0),
            "Mars": SIMD4<Float>(1.0, 0.4, 0.2, 1.0),
            "Jupiter": SIMD4<Float>(0.9, 0.7, 0.5, 1.0),
            "Saturn": SIMD4<Float>(0.9, 0.8, 0.5, 1.0),
            "Uranus": SIMD4<Float>(0.6, 0.8, 0.9, 1.0),
            "Neptune": SIMD4<Float>(0.3, 0.4, 0.9, 1.0)
        ]
        
        let sunMass = catalog.catalog["Sun"]?.mass ?? 1.989e30
        let sun = SimBody(id: UUID(), name: "Sun", mass: sunMass, radius: 6.9634e8, position: .zero, velocity: .zero, acceleration: .zero, isInjected: true, trailPositions: [], color: SIMD4<Float>(1.0, 0.9, 0.3, 1.0), bodyType: .star)
        bodies.append(sun)
        
        for (index, elements) in KeplerianOrbit.allPlanets.enumerated() {
            let name = index < planetNames.count ? planetNames[index] : "Planet \(index)"
            let pos = orbit.position(elements: elements, at: jd)
            let vel = orbit.velocity(elements: elements, at: jd)
            let mass = catalog.catalog[name]?.mass ?? fallbackMasses[name] ?? 5.972e24
            let radius: Double
            switch name {
            case "Mercury": radius = 2.4397e6
            case "Venus": radius = 6.0518e6
            case "Earth": radius = 6.371e6
            case "Mars": radius = 3.3895e6
            case "Jupiter": radius = 6.9911e7
            case "Saturn": radius = 5.8232e7
            case "Uranus": radius = 2.5362e7
            case "Neptune": radius = 2.4622e7
            default: radius = 5.972e6
            }
            let color = colors[name] ?? SIMD4<Float>(0.8, 0.8, 0.8, 1.0)
            let body = SimBody(id: UUID(), name: name, mass: mass, radius: radius, position: pos, velocity: vel, acceleration: .zero, isInjected: true, trailPositions: [], color: color, bodyType: .planet)
            bodies.append(body)
        }
    }
    
    func computeTotalEnergy() -> Double {
        var ke = 0.0
        var pe = 0.0
        for i in 0..<bodies.count {
            let v = bodies[i].velocity
            ke += 0.5 * bodies[i].mass * dot(v, v)
            for j in (i+1)..<bodies.count {
                let dp = bodies[j].position - bodies[i].position
                let dist = length(dp)
                pe -= G * bodies[i].mass * bodies[j].mass / dist
            }
        }
        return ke + pe
    }
    
    func computeAngularMomentum() -> SIMD3<Double> {
        var L = SIMD3<Double>.zero
        for body in bodies {
            // cross product r x v
            let r = body.position
            let v = body.velocity
            let crossProd = SIMD3<Double>(
                r.y * v.z - r.z * v.y,
                r.z * v.x - r.x * v.z,
                r.x * v.y - r.y * v.x
            )
            L += crossProd * body.mass
        }
        return L
    }
    
    private func computeCenterOfMass() {
        var sumMass = 0.0
        var sumRM = SIMD3<Double>.zero
        for body in bodies {
            sumMass += body.mass
            sumRM += body.position * body.mass
        }
        centerOfMass = sumMass > 0 ? (sumRM / sumMass) : .zero
    }
}
