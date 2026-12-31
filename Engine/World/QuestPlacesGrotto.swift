import simd

// REGION 1, NEVERDUSK. Everything of the tale that stands in the neon city. Only this file has to change when the city is built.
// Heights are hints: every thing is set down on the floor within 1.6 m above and 3.4 m below its hint. Keep the NUMBER and ORDER of entries: saves count them.
// Written in the street grid of `City`: metres to the right, height, metres up Noodle Street.
extension QuestPlaces {
    enum Grotto {
        private static func p(_ r: Float, _ y: Float, _ f: Float) -> Vec3 { City.at(r, f, y) + Anchor.sheet[1] }
        static let items: [(KeyItem, Vec3)] = []                         // Aunt Static gives the Tuning Fork
        static let tinker = p(3.4, 6, 19.4), tinkerYaw = City.face(City.left)
        static let pages = [p(-17, 6, 8.4), p(86.4, 19, 98.2), p(-72.4, 0, 132.6), p(-4, 13.9, 177)]

        static let people = [
            Resident("Odalie Broth", .residentOdalie, at: p(-105.0, 9, 90.4), yaw: City.face(City.back) + 0.3),
            Resident("Ines Parcel", .residentInes, at: p(84.6, 19, 66.2), yaw: City.face(City.left), stroll: p(81.8, 19, 63.6)),
            Resident("Aunt Static", .residentStatic, at: p(96.2, 25.9, 85.4), yaw: City.face(City.left)),
            Resident("Mica", .residentMica, at: p(-20.8, 6, 24.6), yaw: City.face(City.back)),
            Resident("Vero Umber", .residentVero, at: p(90.6, 17, 132.2), yaw: City.face(City.back)),
            Resident("Kit Sparrow", .residentKit, at: p(96.8, 27.4, 100.4), yaw: City.face(City.left)),
            Resident("Gladwyn Fairweather", .residentGladwyn, at: p(-60.4, 0, 124.9), yaw: City.face(0))]

        /// The four loudspeakers, low to high, two to three metres apart, all within sight of the second one.
        static let caps = [p(90.4, 25.9, 80.6), p(90.4, 25.9, 83.2), p(91.2, 25.9, 85.6), p(90.4, 25.9, 88.0)]
        /// Three street switches: a round trip of about 45 m, because the first one trips after `QuestSystem.tripTime`.
        static let switches = [p(-115.9, 9, 89.6), p(-100.1, 9, 98.4), p(-100.1, 9, 87.4)]
        /// Where Button flies, up the awnings and over the roof, ending at the radio. Heights are floors too; it hovers above them.
        static let flight = [p(88.0, 19, 70.5), p(91.4, 20.8, 71.0), p(96.2, 22.6, 71.2), p(97.6, 24.3, 75.2), p(97, 25.9, 79.2), p(95.2, 25.9, 82.4), p(94.4, 25.9, 85.8)]
        /// Empty daylight jars, a trail further and further in, up to Gladwyn.
        static let jars = [p(102.6, 17, 124.4), p(30, 0, 130.5), p(-36, 0, 124.2)]
        /// Switches of the four big signs round Mica's roof.
        static let signs = [p(-31.6, 6, 9.8), p(-24.4, 6, 8.6), p(-30.4, 6, 27.4), p(-16.6, 6, 11.4)]
    }
}
