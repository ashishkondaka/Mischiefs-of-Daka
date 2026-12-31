import simd

// REGION 0, TUMBLEWICK. Everything of the tale that stands in the village and its outskirts. Only this file has to change when the village is rebuilt.
// Heights are hints: every thing is set down on the floor within 1.6 m above and 3.4 m below its hint. Keep the NUMBER and ORDER of entries: saves count them.
extension QuestPlaces {
    enum Meadow {
        /// Shears in the Low Hollow, in the wood east of Daka's door; the charm on the little sky isle over the high spring on Orchard Ridge. (Tamsin gives the lens.)
        static let items: [(KeyItem, Vec3)] = [(.gardenShears, Vec3(79, -4, -12.4)), (.emberCharm, Vec3(104.2, 18.6, -96.6))]
        /// Between the market awnings, looking at the fountain.
        static let tinker = Vec3(-4.3, -0.5, -45.6), tinkerYaw: Float = 2.03
        static let pages = [Vec3(-28.6, -3.3, -51.4), Vec3(88.4, -4, -21.4), Vec3(-13, 1.2, -70), Vec3(-26.4, 15, -108.9), Vec3(-45.6, 4.4, -84.4)]

        /// Everyone stands before the house that tells their trade.
        static let people = [
            Resident("Granny Burr", .residentBurr, at: Vec3(-13.2, -0.5, -29.4), yaw: 0.25),
            Resident("Pip", .residentPip, at: Vec3(-8, -1.9, -40), yaw: 1.4, stroll: Vec3(-9.1, -1.9, -43)),
            Resident("Old Tamsin", .residentTamsin, at: Vec3(1.9, 1.1, -42.2), yaw: 1.57),
            Resident("Miller Oat", .residentOat, at: Vec3(-45.4, 4.4, -79.75), yaw: -0.6),
            Resident("Hazel Thorne", .residentHazel, at: Vec3(-24.7, -0.5, -38.8), yaw: -1.5, stroll: Vec3(-26.7, -0.5, -40)),
            Resident("Orrin Clay", .residentOrrin, at: Vec3(-18.3, -0.5, -29.9), yaw: -0.2),
            Resident("Linnet Reed", .residentLinnet, at: Vec3(-9.6, -0.5, -48.5), yaw: 2.5),
            Resident("Dob Nettle", .residentDob, at: Vec3(-16, -0.5, -50.6), yaw: 3.1, stroll: Vec3(-14, -0.5, -51.2))]

        /// One by the lane, one on the path into the Old Wood, one deep in it.
        static let bushes = [Vec3(-27.9, -0.5, -41.7), Vec3(-71, 1.7, -39), Vec3(-98.6, 2.6, -53.6)]
        static let shadow = Vec3(37, 4.9, -88)
        static let pipLamp = Vec3(-8.1, -1.9, -41.4), bridgeLamp = Vec3(0.5, 1.1, -46.1)
        /// Five porch lamps, one by each door of the high ring.
        static let porches = [Vec3(-15.3, -0.5, -29.7), Vec3(-22.9, -0.5, -32), Vec3(-26.3, -0.5, -36.6), Vec3(-20.1, -0.5, -49.6), Vec3(-12, -0.5, -49.5)]
        /// Glove, twine, thimble: a line of crumbs from the lane, past Daka's door, down towards the shears.
        static let crumbs = [Vec3(3.3, 0, -4.6), Vec3(12.2, 0, 4.4), Vec3(61, -0.6, -4.6)]
    }
}
