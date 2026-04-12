import Foundation

enum EventType {
    case solarEclipse, lunarEclipse, planetaryConjunction, opposition
    case transit, meteorShower, perihelion, aphelion
    case equinox, solstice, moonPhase, asteroidFlyby
}

struct AstronomicalEvent {
    let name: String
    let type: EventType
    let date: Date
    let endDate: Date?
    let description: String
    let bodies: [String]
    let magnitude: Double?
    let visibility: String
    
    init(name: String, type: EventType, date: Date, endDate: Date? = nil, description: String, bodies: [String], magnitude: Double? = nil, visibility: String) {
        self.name = name; self.type = type; self.date = date; self.endDate = endDate
        self.description = description; self.bodies = bodies
        self.magnitude = magnitude; self.visibility = visibility
    }
}

class AstronomicalEventCalendar {
    let catalog: [AstronomicalEvent]
    
    init() {
        let fmt = ISO8601DateFormatter()
        func d(_ s: String) -> Date { fmt.date(from: s) ?? Date() }
        
        self.catalog = [
            // Eclipses
            AstronomicalEvent(name: "Total Lunar Eclipse", type: .lunarEclipse,
                date: d("2025-03-14T06:58:00Z"),
                description: "Entire moon passes through Earth's umbral shadow.",
                bodies: ["Earth", "Moon", "Sun"], magnitude: 1.178, visibility: "Americas, W Europe, W Africa"),
            AstronomicalEvent(name: "Partial Solar Eclipse", type: .solarEclipse,
                date: d("2025-03-29T10:48:00Z"),
                description: "Moon covers a portion of the Sun.",
                bodies: ["Earth", "Moon", "Sun"], magnitude: 0.937, visibility: "NW Africa, Europe, N Russia"),
            AstronomicalEvent(name: "Total Lunar Eclipse", type: .lunarEclipse,
                date: d("2025-09-07T18:12:00Z"), endDate: d("2025-09-07T21:00:00Z"),
                description: "Total lunar eclipse visible from Europe, Africa, Asia, Australia.",
                bodies: ["Moon", "Earth"], magnitude: 1.36, visibility: "Europe, Africa, Asia, Australia"),
            AstronomicalEvent(name: "Total Solar Eclipse", type: .solarEclipse,
                date: d("2026-08-12T17:42:00Z"), endDate: d("2026-08-12T19:00:00Z"),
                description: "Total solar eclipse visible from Spain, Iceland, Greenland, and Russia.",
                bodies: ["Sun", "Moon", "Earth"], magnitude: 1.038, visibility: "Spain, Greenland, Iceland, Russia"),

            // Meteor Showers
            AstronomicalEvent(name: "Quadrantid Meteor Shower", type: .meteorShower,
                date: d("2025-01-03T17:00:00Z"), endDate: d("2025-01-04T06:00:00Z"),
                description: "Peak of Quadrantids — up to 110 meteors/hour. Short peak window.",
                bodies: ["2003 EH1"], visibility: "Northern Hemisphere"),
            AstronomicalEvent(name: "Lyrid Meteor Shower", type: .meteorShower,
                date: d("2025-04-22T06:00:00Z"), endDate: d("2025-04-23T06:00:00Z"),
                description: "Peak of Lyrids — up to 18 meteors/hour. Radiant in Lyra.",
                bodies: ["C/1861 G1 Thatcher"], visibility: "Northern Hemisphere"),
            AstronomicalEvent(name: "Eta Aquariid Meteor Shower", type: .meteorShower,
                date: d("2025-05-06T03:00:00Z"), endDate: d("2025-05-07T05:00:00Z"),
                description: "Peak of Eta Aquariids — up to 50 meteors/hour. Debris from Halley's Comet.",
                bodies: ["1P/Halley"], visibility: "Southern Hemisphere favored"),
            AstronomicalEvent(name: "Perseid Meteor Shower", type: .meteorShower,
                date: d("2025-08-12T02:00:00Z"), endDate: d("2025-08-13T05:00:00Z"),
                description: "Peak of Perseids — up to 100 meteors/hour. Radiant in Perseus.",
                bodies: ["109P/Swift-Tuttle"], visibility: "Northern Hemisphere"),
            AstronomicalEvent(name: "Orionid Meteor Shower", type: .meteorShower,
                date: d("2025-10-21T04:00:00Z"), endDate: d("2025-10-22T05:00:00Z"),
                description: "Peak of Orionids — up to 20 meteors/hour. Halley debris.",
                bodies: ["1P/Halley"], visibility: "Both Hemispheres"),
            AstronomicalEvent(name: "Leonid Meteor Shower", type: .meteorShower,
                date: d("2025-11-17T05:00:00Z"),
                description: "Leonids peak, radiant in Leo. ~15 meteors/hour in normal years.",
                bodies: ["55P/Tempel-Tuttle"], visibility: "Both Hemispheres"),
            AstronomicalEvent(name: "Geminid Meteor Shower", type: .meteorShower,
                date: d("2025-12-13T02:00:00Z"), endDate: d("2025-12-14T05:00:00Z"),
                description: "Peak of Geminids — up to 120 meteors/hour. Best annual shower.",
                bodies: ["3200 Phaethon"], visibility: "Both Hemispheres"),

            // Oppositions
            AstronomicalEvent(name: "Mars Opposition", type: .opposition,
                date: d("2025-01-16T02:00:00Z"),
                description: "Mars reaches opposition, opposite the Sun and brightest of the year at magnitude -1.4.",
                bodies: ["Earth", "Mars", "Sun"], magnitude: -1.4, visibility: "Global"),
            AstronomicalEvent(name: "Saturn at Opposition", type: .opposition,
                date: d("2025-09-21T00:00:00Z"),
                description: "Saturn closest to Earth, brightest of the year. Rings well-inclined.",
                bodies: ["Saturn", "Earth", "Sun"], visibility: "Global"),
            AstronomicalEvent(name: "Jupiter at Opposition", type: .opposition,
                date: d("2025-12-01T00:00:00Z"),
                description: "Jupiter at opposition, magnitude -2.8. Excellent viewing all night.",
                bodies: ["Jupiter", "Earth", "Sun"], magnitude: -2.8, visibility: "Global"),
            AstronomicalEvent(name: "Mars at Opposition", type: .opposition,
                date: d("2027-02-19T00:00:00Z"),
                description: "Mars at its closest in years — excellent viewing.",
                bodies: ["Mars", "Earth", "Sun"], visibility: "Global"),

            // Equinoxes & Solstices 2025
            AstronomicalEvent(name: "March Equinox 2025", type: .equinox,
                date: d("2025-03-20T09:02:00Z"),
                description: "Spring equinox in Northern Hemisphere, Autumn in Southern.",
                bodies: ["Sun", "Earth"], visibility: "Global"),
            AstronomicalEvent(name: "June Solstice 2025", type: .solstice,
                date: d("2025-06-21T02:42:00Z"),
                description: "Longest day in Northern Hemisphere, shortest in Southern.",
                bodies: ["Sun", "Earth"], visibility: "Global"),
            AstronomicalEvent(name: "September Equinox 2025", type: .equinox,
                date: d("2025-09-22T18:20:00Z"),
                description: "Autumn equinox in Northern Hemisphere, Spring in Southern.",
                bodies: ["Sun", "Earth"], visibility: "Global"),
            AstronomicalEvent(name: "December Solstice 2025", type: .solstice,
                date: d("2025-12-21T15:03:00Z"),
                description: "Shortest day in Northern Hemisphere, longest in Southern.",
                bodies: ["Sun", "Earth"], visibility: "Global"),

            // Conjunctions
            AstronomicalEvent(name: "Venus-Jupiter Conjunction", type: .planetaryConjunction,
                date: d("2025-07-01T04:00:00Z"),
                description: "Venus and Jupiter within 0.4° of each other in the evening sky.",
                bodies: ["Venus", "Jupiter"], visibility: "Global"),
            AstronomicalEvent(name: "Venus-Saturn Conjunction", type: .planetaryConjunction,
                date: d("2025-03-14T20:00:00Z"),
                description: "Venus and Saturn close together in the evening twilight.",
                bodies: ["Venus", "Saturn"], visibility: "Western sky after sunset"),
        ]
    }
    
    func eventsInRange(from start: Date, to end: Date) -> [AstronomicalEvent] {
        catalog.filter { event in
            let eventStart = event.date
            let eventEnd = event.endDate ?? event.date.addingTimeInterval(3600)
            return eventStart < end && eventEnd > start
        }.sorted { $0.date < $1.date }
    }
    
    func nextEvent(after date: Date) -> AstronomicalEvent? {
        catalog.filter { $0.date > date }.min { $0.date < $1.date }
    }
    
    func nearestEvents(to date: Date, count: Int) -> [AstronomicalEvent] {
        Array(catalog.sorted { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }.prefix(count))
    }
}
