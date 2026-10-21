import Testing
import Foundation
import simd
@testable import Everything

struct NGCParserTests {
    
    @Test func testInstantiation() {
        let parser = NGCParser()
        #expect(parser != nil)
    }
    
    @Test func testParseInvalidURL() {
        let parser = NGCParser()
        #expect(throws: (any Error).self) { try parser.parse(csvURL: URL(fileURLWithPath: "/nonexistent/ngc.csv")) }
    }
    
    @Test func testNGCObjectPosition() {
        let obj = NGCObject(
            id: "M31",
            type: .galaxy,
            ra: 10.68,
            dec: 41.27,
            magnitude: 3.4,
            size: 190.0,
            constellation: "And",
            commonName: "Andromeda"
        )
        
        #expect(obj.position != SIMD3<Double>.zero)
    }
    
    @Test func testDeepSkyTypes() {
        #expect(NGCObject.DeepSkyType.galaxy.rawValue == "G")
        #expect(NGCObject.DeepSkyType.nebula.rawValue == "Nb")
        #expect(NGCObject.DeepSkyType.cluster.rawValue == "C")
    }
}
/// Rows copied verbatim from OpenNGC v20260501 `database_files/NGC.csv`.
struct OpenNGCFormatTests {
    static let csv = """
    Name;Type;RA;Dec;Const;MajAx;MinAx;PosAng;B-Mag;V-Mag;J-Mag;H-Mag;K-Mag;SurfBr;Hubble;Pax;Pm-RA;Pm-Dec;RadVel;Redshift;Cstar U-Mag;Cstar B-Mag;Cstar V-Mag;M;NGC;IC;Cstar Names;Identifiers;Common names;NED notes;OpenNGC notes;Sources
    NGC0104;GCl;00:24:05.36;-72:04:53.2;Tuc;31.80;;;5.78;4.09;2.29;1.76;1.54;;;0.1951;5.250;-2.530;-17;-0.000057;;;;;;;;2MASX J00240535-7204531,C 106,MWSC 0038;47 Tuc Cluster;;;Type:1
    NGC0224;G;00:42:44.35;+41:16:08.6;And;177.83;69.66;35;4.29;3.44;2.09;1.28;0.98;23.63;Sb;6.0000;;;-300;-0.001000;;;;031;;;;2MASX J00424433+4116074,PGC 002557;Andromeda Galaxy;;;Type:1
    NGC1976;Cl+N;05:35:16.48;-05:23:22.8;Ori;90.00;60.00;;4.00;4.00;;;;;;;1.670;-0.300;28;0.000093;;;;042;;;;LBN 974,MWSC 0582;Great Orion Nebula,Orion Nebula;;;Type:1
    IC0001;**;00:08:27.05;+27:43:03.6;Peg;;;;;;;;;;;;;;;;;;;;;;;;;;;Type:1
    NGC0001;Dup;00:07:15.84;+27:42:29.1;Peg;;;;;;;;;;;;;;;;;;;;;;;;;;;Type:1
    """

    private func parse() throws -> [NGCObject] {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ngc-\(UUID().uuidString).csv")
        try Data(Self.csv.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        return try NGCParser().parse(csvURL: url)
    }

    @Test func parsesSexagesimalCoordinates() throws {
        let m31 = try #require(try parse().first { $0.id == "NGC0224" })
        #expect(abs(m31.ra - (0 + 42.0 / 60 + 44.35 / 3600)) < 1e-9) // hours
        #expect(abs(m31.dec - (41 + 16.0 / 60 + 8.6 / 3600)) < 1e-9)
        let tuc = try #require(try parse().first { $0.id == "NGC0104" })
        #expect(abs(tuc.dec - -(72 + 4.0 / 60 + 53.2 / 3600)) < 1e-9)
    }

    @Test func mapsTypesNamesAndMagnitudes() throws {
        let objects = try parse()
        let m31 = try #require(objects.first { $0.id == "NGC0224" })
        #expect(m31.type == .galaxy)
        #expect(m31.commonName == "Andromeda Galaxy")
        #expect(m31.messier == 31)
        #expect(m31.magnitude == 3.44)
        #expect(m31.size == 177.83)
        #expect(m31.constellation == "And")
        #expect(objects.first { $0.id == "NGC0104" }?.type == .globularCluster)
        #expect(objects.first { $0.id == "NGC1976" }?.type == .nebula)
        #expect(objects.first { $0.id == "NGC1976" }?.commonName == "Great Orion Nebula")
        #expect(objects.first { $0.id == "IC0001" }?.type == .other)
    }

    @Test func skipsDuplicateEntries() throws {
        let ids = try parse().map(\.id)
        #expect(ids == ["NGC0104", "NGC0224", "NGC1976", "IC0001"])
    }
}

struct DeepSkySearchTests {
    @Test func messierDesignationFindsTheObject() {
        let m31 = NGCObject(id: "NGC0224", type: .galaxy, ra: 0.71, dec: 41.27, magnitude: 3.44,
                            size: 177.83, constellation: "And", commonName: "Andromeda Galaxy", messier: 31)
        let index = SearchIndex()
        index.build(stars: [], bodies: [], satellites: [], deepSky: [m31])
        #expect(index.search(query: "M31").first?.entry.id == "dso-NGC0224")
        #expect(index.search(query: "andromeda").first?.entry.id == "dso-NGC0224")
    }
}
