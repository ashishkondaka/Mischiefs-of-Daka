import simd

// REGION 2, GALEHITCH. Everything of the tale that stands in the sky harbour. The harbour itself is LevelCliffs.swift.
// Heights are hints: every thing is set down on the floor within 1.6 m above and 3.4 m below its hint. Keep the NUMBER and ORDER of entries: saves count them.
extension QuestPlaces {
    enum Cliffs {
        static let items: [(KeyItem, Vec3)] = [(.stormVane, Vec3(196.4, 38.4, -561.4))]
        static let tinker = Vec3(74.6, 16, -511.4), tinkerYaw: Float = 2.4
        static let pages = [Vec3(73.8, 14, -472.4), Vec3(-90.4, 20.5, -588), Vec3(100.4, 16, -511), Vec3(196.2, 36.5, -568.6)]

        static let people = [
            Resident("Tansy Thistledown", .residentTansy, at: Vec3(86.6, 14, -476.4), yaw: 1.2),
            Resident("Captain Marrow", .residentMarrow, at: Vec3(64.6, 14, -478.6), yaw: 1.5, stroll: Vec3(65, 14, -482.4)),
            Resident("Pell the Baker", .residentPell, at: Vec3(71.8, 16, -513.2), yaw: .pi),
            Resident("Granny Oatley", .residentOatley, at: Vec3(93.6, 16, -511.4), yaw: 1.4),
            Resident("Hesper Loom", .residentHesper, at: Vec3(63.6, 16, -510.4), yaw: 2.9),
            Resident("Corin Latch", .residentCorin, at: Vec3(84.6, 16, -502.6), yaw: -2, stroll: Vec3(88, 16, -502.4)),
            Resident("Old Bramwick", .residentBramwick, at: Vec3(-116.6, 43, -613.6), yaw: 1.2)]

        /// A lap of the quay: each puff at most eight metres from the last.
        static let puffs = [Vec3(84.0, 14, -474.6), Vec3(78.0, 14, -476.6), Vec3(72.4, 14, -475.6), Vec3(67.4, 14, -480.4), Vec3(70.4, 14, -486.2),
                            Vec3(76.6, 14, -484.6), Vec3(83.6, 14, -483.6), Vec3(90, 14, -484), Vec3(94.4, 14, -478.4), Vec3(90, 14, -474.4)]
        static let buns = [Vec3(77.4, 16, -515), Vec3(84.6, 16, -499.4), Vec3(95, 16, -504.6), Vec3(66.4, 16, -513.8), Vec3(74, 16, -500.4)]
        static let tongues = [Vec3(-58, 20.5, -588), Vec3(97.6, 16, -510.8), Vec3(192, 36.5, -558.4)]
        static let chime = Vec3(-115, 43, -607.6)
        /// The Long Table (4.2 m along x) with six chairs, and the two places the seventh may stand.
        static let table = Vec3(88, 16, -512.4), headChair = Vec3(85.2, 16, -512.4), doorChair = Vec3(86.4, 16, -506.4)
        /// The grounded ship: middle of its keel line, 11 m long, floating free of the quay. NOT set down on a floor. It rises by `QuestSystem.shipRise`.
        static let ship = Vec3(52.4, 13.2, -480), shipYaw: Float = 0.06
        /// Three lift-bags on the quay, each with room for a 1.2 m balloon.
        static let bags = [Vec3(61.4, 14, -474.6), Vec3(61.4, 14, -482.4), Vec3(67.4, 14, -472)]
        static let knots = [Vec3(68.4, 16, -503), Vec3(193.4, 36.5, -565.6), Vec3(-122.4, 43, -608.4)]
    }
}
