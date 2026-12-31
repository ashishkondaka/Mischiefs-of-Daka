import simd

// REGION 3, THE SKYHEARTH. Everything of the tale that stands in the frozen observatory. Only this file has to change when it is rebuilt.
// Heights are hints: every thing is set down on the floor within 1.6 m above and 3.4 m below its hint. Keep the NUMBER and ORDER of entries: saves count them.
extension QuestPlaces {
    enum Hearth {
        static let items: [(KeyItem, Vec3)] = []
        static let tinker = Vec3(89.2, 41, -825.6), tinkerYaw: Float = 1.9          // by the foot of the climb
        static let pages = [Vec3(-14, 46, -794)]                                     // in the hall, under the great glass
        static let people: [Resident] = []                               // nobody lives here now. That is rather the point

        /// Where Hush sits after the Snuffer: in the open, facing the view.
        static let hush = Vec3(85.6, 48, -890.6)
        /// The nine bedside lamps, in the order of `StoryScene.guests`: just inside the doors along the runs.
        static let rooms = zip(Observatory.lodges.indices, [Float(44), 41, 45.4, 45.4, 46, 46, 42, 41.5, 41]).map { i, y in Observatory.lodge(i, floor: y).point(Observatory.doorstep) + Anchor.sheet[3] }
        /// The three weights of the sky clock, on their chains: at the east stop of the ring, in the hall, at the foot of the climb.
        static let weights = [Vec3(97.5, 46, -776), Vec3(-17, 46, -779), Vec3(92, 41, -836)]
    }
}
