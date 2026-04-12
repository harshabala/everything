import Foundation

enum BodyType {
    case star, planet, dwarfPlanet, moon, asteroid, comet, ring
}

enum CelestialBodyID: Int {
    case solarSystemBarycenter = 0
    case mercury = 1, venus = 2, earthMoonBarycenter = 3, mars = 4, jupiter = 5
    case saturn = 6, uranus = 7, neptune = 8, pluto = 9, sun = 10
    case moon = 301, earth = 399
    case io = 501, europa = 502, ganymede = 503, callisto = 504
    case titan = 606, enceladus = 602, mimas = 601, rhea = 605
    case triton = 801
    case charon = 901
    case phobos = 401, deimos = 402
    case unknown = -1
}

struct CelestialBodyInfo {
    let id: CelestialBodyID
    let name: String
    let alternateNames: [String]
    let type: BodyType
    let mass: Double
    let radius: Double
    let meanRadius: Double
    let equatorialRadius: Double
    let polarRadius: Double
    let flattening: Double
    let surfaceGravity: Double
    let escapeVelocity: Double
    let rotationPeriod: Double
    let axialTilt: Double
    let albedo: Double
    let absoluteMagnitude: Double
    let apparentMagnitude: Double?
    let temperature: Double
    let hasAtmosphere: Bool
    let atmosphereComposition: String?
    let atmospherePressure: Double?
    let atmosphereHeight: Double?
    let hasRings: Bool
    let ringInnerRadius: Double?
    let ringOuterRadius: Double?
    let ringOpacity: Double?
    let hasMagneticField: Bool
    let numberOfMoons: Int
    let textureName: String?
    let normalMapName: String?
    let specularMapName: String?
    let nightTextureName: String?
    let cloudTextureName: String?
    let description: String
    let funFacts: [String]
    let discoveredBy: String?
    let discoveryYear: Int?
    let namedAfter: String?
}

class SolarSystemCatalog {
    static let shared = SolarSystemCatalog()
    let catalog: [String: CelestialBodyInfo]
    
    init() {
        var bodies: [CelestialBodyInfo] = []
        
        // MARK: - Sun
        bodies.append(CelestialBodyInfo(
            id: .sun, name: "Sun", alternateNames: ["Sol", "Helios"], type: .star, mass: 1.989e30, radius: 6.9634e8,
            meanRadius: 6.9634e8, equatorialRadius: 6.9634e8, polarRadius: 6.9634e8, flattening: 0.000009,
            surfaceGravity: 274.0, escapeVelocity: 617700.0, rotationPeriod: 2114000.0, axialTilt: 0.1265,
            albedo: 0.0, absoluteMagnitude: 4.83, apparentMagnitude: -26.74, temperature: 5778.0,
            hasAtmosphere: true, atmosphereComposition: "Hydrogen 73.46%, Helium 24.85%", atmospherePressure: nil,
            atmosphereHeight: nil, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: true, numberOfMoons: 0, textureName: "sun_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "The Sun is a G-type main-sequence star (G2V) at the center of our Solar System. It contains 99.86% of the total mass and provides virtually all the energy that drives Earth's climate and weather systems. Its core reaches 15 million °C where hydrogen fuses into helium at a rate of 600 million tons per second.",
            funFacts: [
                "The Sun converts 4 million tons of matter into energy every second through nuclear fusion.",
                "Light from the Sun takes approximately 8 minutes and 20 seconds to reach Earth.",
                "The Sun's core temperature is about 15 million °C — hot enough to fuse hydrogen into helium.",
                "It has enough fuel to continue burning for approximately another 5 billion years.",
                "The Sun's magnetic field reverses polarity approximately every 11 years."
            ], discoveredBy: nil, discoveryYear: nil, namedAfter: "Latin: Sol; Greek: Helios"))

        // MARK: - Mercury
        bodies.append(CelestialBodyInfo(
            id: .mercury, name: "Mercury", alternateNames: ["Hermes"], type: .planet, mass: 3.285e23, radius: 2.4397e6,
            meanRadius: 2.4397e6, equatorialRadius: 2.4397e6, polarRadius: 2.4397e6, flattening: 0.0,
            surfaceGravity: 3.7, escapeVelocity: 4250.0, rotationPeriod: 5067014.4, axialTilt: 0.034,
            albedo: 0.142, absoluteMagnitude: -0.42, apparentMagnitude: -1.9, temperature: 440.0,
            hasAtmosphere: false, atmosphereComposition: "Trace: sodium, potassium, oxygen", atmospherePressure: 0.0,
            atmosphereHeight: nil, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: true, numberOfMoons: 0, textureName: "mercury_texture", normalMapName: "mercury_normalmap",
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Mercury is the smallest and innermost planet in the Solar System. Its surface is heavily cratered, resembling Earth's Moon. Despite being closest to the Sun, Venus is actually hotter due to Mercury's lack of a substantial atmosphere.",
            funFacts: [
                "A day on Mercury (sunrise to sunrise) lasts 176 Earth days — twice its year of 88 days.",
                "Mercury's surface temperature swings from -180°C at night to 430°C during the day.",
                "It has the most eccentric orbit of any planet, ranging from 46 to 70 million km from the Sun.",
                "Mercury has a huge iron core that makes up 85% of its radius.",
                "Despite its small size, Mercury has a weak but genuine magnetic field."
            ], discoveredBy: nil, discoveryYear: nil, namedAfter: "Roman messenger god Mercury"))

        // MARK: - Venus
        bodies.append(CelestialBodyInfo(
            id: .venus, name: "Venus", alternateNames: ["Aphrodite", "Morning Star", "Evening Star"], type: .planet,
            mass: 4.867e24, radius: 6.0518e6,
            meanRadius: 6.0518e6, equatorialRadius: 6.0518e6, polarRadius: 6.0518e6, flattening: 0.0,
            surfaceGravity: 8.87, escapeVelocity: 10360.0, rotationPeriod: -20996798.4, axialTilt: 2.644,
            albedo: 0.689, absoluteMagnitude: -4.47, apparentMagnitude: -4.6, temperature: 737.0,
            hasAtmosphere: true, atmosphereComposition: "CO₂ 96.5%, N₂ 3.5%", atmospherePressure: 9200000.0,
            atmosphereHeight: 250000.0, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: false, numberOfMoons: 0, textureName: "venus_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: "venus_clouds",
            description: "Venus is Earth's closest neighbor and is often called Earth's 'twin' due to similar size and mass. However, its surface is a hellscape of crushing pressure and extreme heat, with a runaway greenhouse effect that makes it the hottest planet in the Solar System at 465°C.",
            funFacts: [
                "Venus rotates backwards (retrograde) — the Sun rises in the west and sets in the east.",
                "A day on Venus (243 Earth days) is longer than its year (225 Earth days).",
                "Its atmospheric pressure at the surface is 92 times that of Earth — equivalent to being 900m underwater.",
                "Venus has over 1,600 major volcanoes, more than any other planet in the Solar System.",
                "The entire surface of Venus was reshaped by volcanic activity roughly 300-500 million years ago."
            ], discoveredBy: nil, discoveryYear: nil, namedAfter: "Roman goddess of love and beauty"))

        // MARK: - Earth
        bodies.append(CelestialBodyInfo(
            id: .earth, name: "Earth", alternateNames: ["Terra", "Gaia", "The Blue Marble"], type: .planet,
            mass: 5.972e24, radius: 6371000.0, meanRadius: 6371000.0, equatorialRadius: 6378137.0, polarRadius: 6356752.0,
            flattening: 0.0033528, surfaceGravity: 9.80665, escapeVelocity: 11186.0, rotationPeriod: 86164.0, axialTilt: 0.409,
            albedo: 0.30, absoluteMagnitude: 3.82, apparentMagnitude: nil, temperature: 288.0,
            hasAtmosphere: true, atmosphereComposition: "N₂ 78%, O₂ 21%, Ar 0.93%, CO₂ 0.04%", atmospherePressure: 101325.0,
            atmosphereHeight: 8500.0, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: true, numberOfMoons: 1, textureName: "earth_texture_8k", normalMapName: "earth_normalmap_8k",
            specularMapName: nil, nightTextureName: "earth_night_8k", cloudTextureName: "earth_clouds_8k",
            description: "Earth is the third planet from the Sun and the only known planet to harbour life. Its surface is 71% water, earning it the nickname 'The Blue Marble'. Earth has a powerful magnetic field generated by its liquid iron core that protects the surface from harmful solar radiation.",
            funFacts: [
                "Earth is not perfectly round — it bulges at the equator due to its rotation, making it an oblate spheroid.",
                "A year on Earth is actually 365.25 days — the extra 0.25 accumulates into a leap day every 4 years.",
                "Earth's inner core is as hot as the surface of the Sun (~5,400°C), yet remains solid due to immense pressure.",
                "The Moon is slowly moving away from Earth at 3.8 cm per year, the same rate fingernails grow.",
                "If Earth's history were compressed into a 24-hour day, humans appeared in the last 1.5 seconds."
            ], discoveredBy: nil, discoveryYear: nil, namedAfter: "Old English: 'eorþe', Germanic origin"))

        // MARK: - Moon
        bodies.append(CelestialBodyInfo(
            id: .moon, name: "Moon", alternateNames: ["Luna", "Selene"], type: .moon,
            mass: 7.342e22, radius: 1.7371e6,
            meanRadius: 1.7371e6, equatorialRadius: 1.7381e6, polarRadius: 1.7360e6, flattening: 0.0012,
            surfaceGravity: 1.62, escapeVelocity: 2380.0, rotationPeriod: 2360592.0, axialTilt: 0.0269,
            albedo: 0.136, absoluteMagnitude: 0.21, apparentMagnitude: -12.74, temperature: 250.0,
            hasAtmosphere: false, atmosphereComposition: nil, atmospherePressure: 0.0,
            atmosphereHeight: nil, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: false, numberOfMoons: 0, textureName: "moon_texture", normalMapName: "moon_normalmap",
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "The Moon is Earth's only natural satellite and the fifth-largest moon in the Solar System. It is tidally locked, always showing the same face to Earth. Its surface is marked by impact craters, dark basaltic maria (seas), and bright highlands.",
            funFacts: [
                "The Moon is tidally locked — we always see the same face from Earth.",
                "It was born from a giant impact between early Earth and a Mars-sized body called Theia ~4.5 billion years ago.",
                "There is water ice in permanently shadowed craters near the lunar poles.",
                "Moonquakes can last up to 10 minutes due to the lack of water to dampen seismic vibrations.",
                "12 humans have walked on the Moon during NASA's Apollo program (1969-1972)."
            ], discoveredBy: nil, discoveryYear: nil, namedAfter: "Latin: Luna; Greek: Selene"))

        // MARK: - Mars
        bodies.append(CelestialBodyInfo(
            id: .mars, name: "Mars", alternateNames: ["The Red Planet", "Ares"], type: .planet,
            mass: 6.39e23, radius: 3.3895e6,
            meanRadius: 3.3895e6, equatorialRadius: 3.3962e6, polarRadius: 3.3762e6, flattening: 0.00589,
            surfaceGravity: 3.72, escapeVelocity: 5030.0, rotationPeriod: 88643.0, axialTilt: 0.4396,
            albedo: 0.17, absoluteMagnitude: -1.601, apparentMagnitude: -2.91, temperature: 210.0,
            hasAtmosphere: true, atmosphereComposition: "CO₂ 95.3%, N₂ 2.7%, Ar 1.6%", atmospherePressure: 636.0,
            atmosphereHeight: 11100.0, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: false, numberOfMoons: 2, textureName: "mars_texture", normalMapName: "mars_normalmap",
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Mars is the fourth planet from the Sun, known as 'The Red Planet' due to iron oxide (rust) on its surface. It hosts the largest volcano (Olympus Mons) and the longest canyon (Valles Marineris) in the Solar System. Evidence suggests liquid water once flowed on its surface.",
            funFacts: [
                "Olympus Mons is 2.5 times taller than Mount Everest and nearly the size of France.",
                "Valles Marineris is 4,000 km long — it would stretch across the entire continental United States.",
                "Mars has seasons like Earth because of a similar axial tilt (25.19°).",
                "A Martian day (sol) is only 37 minutes longer than an Earth day.",
                "Mars has the largest dust storms in the Solar System, sometimes engulfing the entire planet."
            ], discoveredBy: nil, discoveryYear: nil, namedAfter: "Roman god of war"))

        // MARK: - Jupiter
        bodies.append(CelestialBodyInfo(
            id: .jupiter, name: "Jupiter", alternateNames: ["Jove", "Zeus"], type: .planet,
            mass: 1.898e27, radius: 6.9911e7,
            meanRadius: 6.9911e7, equatorialRadius: 7.1492e7, polarRadius: 6.6854e7, flattening: 0.06487,
            surfaceGravity: 24.79, escapeVelocity: 59500.0, rotationPeriod: 35730.0, axialTilt: 0.05462,
            albedo: 0.538, absoluteMagnitude: -9.40, apparentMagnitude: -2.94, temperature: 165.0,
            hasAtmosphere: true, atmosphereComposition: "H₂ 89.8%, He 10.2%", atmospherePressure: nil,
            atmosphereHeight: nil, hasRings: true, ringInnerRadius: 9.2e7, ringOuterRadius: 2.29e8, ringOpacity: 0.001,
            hasMagneticField: true, numberOfMoons: 95, textureName: "jupiter_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Jupiter is the largest planet in the Solar System, with a mass greater than all other planets combined. Its Great Red Spot — a massive anticyclonic storm — has been raging for at least 350 years. Jupiter's powerful magnetic field creates intense aurora and dangerous radiation belts.",
            funFacts: [
                "Jupiter's Great Red Spot is a storm larger than Earth that has persisted for over 350 years.",
                "It has the strongest magnetic field of any planet — 20,000 times stronger than Earth's.",
                "Jupiter rotates so fast (once every ~10 hours) that it visibly bulges at its equator.",
                "If Jupiter were 80× more massive, it would have become a star.",
                "Jupiter acts as a 'cosmic vacuum cleaner', deflecting asteroids and comets away from the inner solar system."
            ], discoveredBy: nil, discoveryYear: nil, namedAfter: "Roman king of the gods"))

        // MARK: - Saturn
        bodies.append(CelestialBodyInfo(
            id: .saturn, name: "Saturn", alternateNames: ["Kronos"], type: .planet,
            mass: 5.683e26, radius: 5.8232e7,
            meanRadius: 5.8232e7, equatorialRadius: 6.0268e7, polarRadius: 5.4364e7, flattening: 0.09796,
            surfaceGravity: 10.44, escapeVelocity: 35500.0, rotationPeriod: 38016.0, axialTilt: 0.466,
            albedo: 0.499, absoluteMagnitude: -8.88, apparentMagnitude: -0.55, temperature: 134.0,
            hasAtmosphere: true, atmosphereComposition: "H₂ 96.3%, He 3.25%", atmospherePressure: nil,
            atmosphereHeight: nil, hasRings: true, ringInnerRadius: 6.63e7, ringOuterRadius: 1.207e8, ringOpacity: 0.4,
            hasMagneticField: true, numberOfMoons: 146, textureName: "saturn_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Saturn is the sixth planet from the Sun and the second-largest in the Solar System. Its iconic ring system, composed primarily of water ice and rocky debris, extends hundreds of thousands of kilometers but is only about 10 meters thick on average.",
            funFacts: [
                "Saturn is less dense than water — if you could find a big enough bathtub, it would float.",
                "Its rings are made of billions of particles ranging in size from grains of sand to houses.",
                "Saturn's moon Titan has a thicker atmosphere than Earth and liquid methane lakes on its surface.",
                "The rings are only about 10-100 meters thick despite spanning 282,000 km.",
                "Saturn's hexagonal storm at its north pole is large enough to fit four Earths inside."
            ], discoveredBy: nil, discoveryYear: nil, namedAfter: "Roman god of agriculture and time"))

        // MARK: - Uranus
        bodies.append(CelestialBodyInfo(
            id: .uranus, name: "Uranus", alternateNames: ["Ouranos", "George's Star"], type: .planet,
            mass: 8.681e25, radius: 2.5362e7,
            meanRadius: 2.5362e7, equatorialRadius: 2.5559e7, polarRadius: 2.4973e7, flattening: 0.02293,
            surfaceGravity: 8.87, escapeVelocity: 21300.0, rotationPeriod: -62064.0, axialTilt: 1.706,
            albedo: 0.488, absoluteMagnitude: -7.19, apparentMagnitude: 5.38, temperature: 76.0,
            hasAtmosphere: true, atmosphereComposition: "H₂ 82.5%, He 15.2%, CH₄ 2.3%", atmospherePressure: nil,
            atmosphereHeight: nil, hasRings: true, ringInnerRadius: 3.8e7, ringOuterRadius: 5.1e7, ringOpacity: 0.01,
            hasMagneticField: true, numberOfMoons: 28, textureName: "uranus_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Uranus is the seventh planet from the Sun and is unique for rolling around the Sun on its side with an axial tilt of 97.77°. This extreme tilt means each pole gets about 42 years of continuous sunlight followed by 42 years of darkness.",
            funFacts: [
                "Uranus rotates on its side with a tilt of 97.77°, likely from a massive ancient collision.",
                "It was originally named 'George's Star' by its discoverer William Herschel, in honor of King George III.",
                "Uranus takes 84 Earth years to complete one orbit around the Sun.",
                "Wind speeds on Uranus can exceed 900 km/h.",
                "Its blue-green color comes from methane in the atmosphere absorbing red light."
            ], discoveredBy: "William Herschel", discoveryYear: 1781, namedAfter: "Greek god of the sky"))

        // MARK: - Neptune
        bodies.append(CelestialBodyInfo(
            id: .neptune, name: "Neptune", alternateNames: ["Poseidon"], type: .planet,
            mass: 1.024e26, radius: 2.4622e7,
            meanRadius: 2.4622e7, equatorialRadius: 2.4764e7, polarRadius: 2.4341e7, flattening: 0.01708,
            surfaceGravity: 11.15, escapeVelocity: 23500.0, rotationPeriod: 57996.0, axialTilt: 0.494,
            albedo: 0.442, absoluteMagnitude: -6.87, apparentMagnitude: 7.67, temperature: 72.0,
            hasAtmosphere: true, atmosphereComposition: "H₂ 80%, He 19%, CH₄ 1.5%", atmospherePressure: nil,
            atmosphereHeight: nil, hasRings: true, ringInnerRadius: 4.18e7, ringOuterRadius: 6.26e7, ringOpacity: 0.003,
            hasMagneticField: true, numberOfMoons: 16, textureName: "neptune_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Neptune is the eighth and farthest known planet from the Sun. Despite receiving very little sunlight at 30 AU, it has the fastest winds in the Solar System — exceeding 2,100 km/h. Neptune was the first planet found through mathematical prediction rather than direct observation.",
            funFacts: [
                "Neptune has the strongest sustained winds of any planet — over 2,100 km/h.",
                "It was discovered mathematically before it was seen — predicted by Le Verrier in 1846.",
                "Neptune takes 164.8 Earth years to complete one orbit around the Sun.",
                "Its moon Triton orbits backwards (retrograde), likely a captured Kuiper Belt object.",
                "Neptune's deep blue color is caused by methane, like Uranus, but an unknown compound intensifies it."
            ], discoveredBy: "Johann Galle", discoveryYear: 1846, namedAfter: "Roman god of the sea"))

        // MARK: - Pluto
        bodies.append(CelestialBodyInfo(
            id: .pluto, name: "Pluto", alternateNames: ["Hades", "(134340) Pluto"], type: .dwarfPlanet,
            mass: 1.303e22, radius: 1.1883e6,
            meanRadius: 1.1883e6, equatorialRadius: 1.1883e6, polarRadius: 1.1883e6, flattening: 0.0,
            surfaceGravity: 0.62, escapeVelocity: 1230.0, rotationPeriod: -551856.0, axialTilt: 2.138,
            albedo: 0.72, absoluteMagnitude: -1.0, apparentMagnitude: 14.0, temperature: 44.0,
            hasAtmosphere: true, atmosphereComposition: "N₂, CH₄, CO", atmospherePressure: 1.0,
            atmosphereHeight: nil, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: false, numberOfMoons: 5, textureName: "pluto_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Pluto is a dwarf planet in the Kuiper Belt, reclassified from planet status in 2006 by the IAU. NASA's New Horizons spacecraft revealed a surprising world with mountains of water ice, a heart-shaped nitrogen glacier (Sputnik Planitia), and a thin atmosphere.",
            funFacts: [
                "Pluto's heart-shaped region, Sputnik Planitia, is a nitrogen ice glacier the size of Texas.",
                "It takes 248 Earth years for Pluto to complete one orbit around the Sun.",
                "Pluto and its largest moon Charon are tidally locked — they always show the same face to each other.",
                "From Pluto's surface, the Sun would appear as a very bright star; sunlight there is 1,600× dimmer than Earth.",
                "Pluto was discovered in 1930 by Clyde Tombaugh and was considered the ninth planet until 2006."
            ], discoveredBy: "Clyde Tombaugh", discoveryYear: 1930, namedAfter: "Roman god of the underworld"))

        // MARK: - Major Moons
        bodies.append(CelestialBodyInfo(
            id: .io, name: "Io", alternateNames: ["Jupiter I"], type: .moon,
            mass: 8.932e22, radius: 1.8216e6,
            meanRadius: 1.8216e6, equatorialRadius: 1.8216e6, polarRadius: 1.8216e6, flattening: 0.0,
            surfaceGravity: 1.796, escapeVelocity: 2558.0, rotationPeriod: 152854.0, axialTilt: 0.05,
            albedo: 0.63, absoluteMagnitude: -1.68, apparentMagnitude: 5.02, temperature: 130.0,
            hasAtmosphere: true, atmosphereComposition: "SO₂", atmospherePressure: 0.00003,
            atmosphereHeight: nil, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: false, numberOfMoons: 0, textureName: "io_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Io is the innermost of Jupiter's four Galilean moons and the most volcanically active body in the Solar System, with over 400 active volcanoes. Tidal heating from Jupiter drives continuous volcanic eruptions that constantly resurface Io.",
            funFacts: [
                "Io has over 400 active volcanoes, making it the most volcanically active body in the Solar System.",
                "Its surface is constantly refreshed by volcanic activity — no impact craters survive for long.",
                "Some volcanic plumes on Io jet material 500 km above its surface.",
                "Io's orbit pumps a cloud of sulfur and oxygen ions into Jupiter's magnetosphere."
            ], discoveredBy: "Galileo Galilei", discoveryYear: 1610, namedAfter: "Greek mythological priestess loved by Zeus"))

        bodies.append(CelestialBodyInfo(
            id: .europa, name: "Europa", alternateNames: ["Jupiter II"], type: .moon,
            mass: 4.7998e22, radius: 1.5608e6,
            meanRadius: 1.5608e6, equatorialRadius: 1.5608e6, polarRadius: 1.5608e6, flattening: 0.0,
            surfaceGravity: 1.314, escapeVelocity: 2025.0, rotationPeriod: 306823.0, axialTilt: 0.1,
            albedo: 0.67, absoluteMagnitude: -1.41, apparentMagnitude: 5.29, temperature: 102.0,
            hasAtmosphere: false, atmosphereComposition: "Trace O₂", atmospherePressure: 0.0,
            atmosphereHeight: nil, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: false, numberOfMoons: 0, textureName: "europa_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Europa is one of Jupiter's Galilean moons, covered in a smooth shell of water ice. Beneath this ice lies a global subsurface ocean containing more than twice the water found on Earth. This makes Europa one of the most promising places to search for extraterrestrial life.",
            funFacts: [
                "Europa likely has a subsurface ocean containing more water than all of Earth's oceans combined.",
                "Its icy surface is one of the smoothest in the Solar System — few craters survive the constant resurfacing.",
                "Water plumes may erupt from cracks in the ice, similar to geysers on Earth.",
                "NASA's Europa Clipper mission, launched in 2024, will study its habitability potential."
            ], discoveredBy: "Galileo Galilei", discoveryYear: 1610, namedAfter: "Phoenician princess abducted by Zeus"))

        bodies.append(CelestialBodyInfo(
            id: .titan, name: "Titan", alternateNames: ["Saturn VI"], type: .moon,
            mass: 1.3452e23, radius: 2.5747e6,
            meanRadius: 2.5747e6, equatorialRadius: 2.5747e6, polarRadius: 2.5747e6, flattening: 0.0,
            surfaceGravity: 1.352, escapeVelocity: 2639.0, rotationPeriod: 1377650.0, axialTilt: 0.0,
            albedo: 0.22, absoluteMagnitude: -1.28, apparentMagnitude: 8.28, temperature: 94.0,
            hasAtmosphere: true, atmosphereComposition: "N₂ 98.4%, CH₄ 1.4%", atmospherePressure: 146700.0,
            atmosphereHeight: 600000.0, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: false, numberOfMoons: 0, textureName: "titan_texture", normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Titan is Saturn's largest moon and the second-largest moon in the Solar System. It is the only moon with a dense atmosphere (thicker than Earth's) and the only other body in the Solar System with stable surface liquids — lakes and seas of liquid methane and ethane.",
            funFacts: [
                "Titan has a denser atmosphere than Earth — 1.45 times the surface pressure.",
                "It has lakes and seas of liquid methane and ethane, visible from orbit by Cassini's radar.",
                "Huygens probe landed on Titan in 2005 — the most distant landing ever achieved.",
                "You could strap wings to your arms and fly on Titan due to its low gravity and thick atmosphere.",
                "Titan may have a subsurface ocean of liquid water beneath its icy crust."
            ], discoveredBy: "Christiaan Huygens", discoveryYear: 1655, namedAfter: "Pre-Olympian gods in Greek mythology"))

        // MARK: - Phobos & Deimos
        bodies.append(CelestialBodyInfo(
            id: .phobos, name: "Phobos", alternateNames: ["Mars I"], type: .moon,
            mass: 1.0659e16, radius: 11266.0,
            meanRadius: 11266.0, equatorialRadius: 13100.0, polarRadius: 9300.0, flattening: 0.29,
            surfaceGravity: 0.0057, escapeVelocity: 11.39, rotationPeriod: 27553.0, axialTilt: 0.0,
            albedo: 0.071, absoluteMagnitude: 11.8, apparentMagnitude: 11.4, temperature: 233.0,
            hasAtmosphere: false, atmosphereComposition: nil, atmospherePressure: 0.0,
            atmosphereHeight: nil, hasRings: false, ringInnerRadius: nil, ringOuterRadius: nil, ringOpacity: nil,
            hasMagneticField: false, numberOfMoons: 0, textureName: nil, normalMapName: nil,
            specularMapName: nil, nightTextureName: nil, cloudTextureName: nil,
            description: "Phobos is the larger and closer of Mars's two moons. It orbits only 6,000 km above the Martian surface and is slowly spiraling inward, destined to either crash into Mars or disintegrate into a ring system in about 50 million years.",
            funFacts: [
                "Phobos orbits Mars faster than Mars rotates, so it rises in the west and sets in the east.",
                "It will crash into Mars or break apart into a ring in about 50 million years.",
                "Phobos is one of the darkest objects in the Solar System.",
                "Its largest crater, Stickney, is nearly half the moon's diameter."
            ], discoveredBy: "Asaph Hall", discoveryYear: 1877, namedAfter: "Greek god of fear"))

        // Build dictionary
        var dict: [String: CelestialBodyInfo] = [:]
        for body in bodies {
            dict[body.name.lowercased()] = body
        }
        self.catalog = dict
    }
}
