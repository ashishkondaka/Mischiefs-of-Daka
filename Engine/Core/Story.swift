/// The pictures the storybook can paint.
enum StoryArt: Int, CaseIterable { case twoKeepers, lampsOut, gloamsRise, wickSetsOut, hushAtDawn, emptyChair, coldWinter, firstFlame, hushRemembers, islesAlight, twoKeepersAgain }
struct StoryPage { var art: StoryArt; var text: String }

/// Told in pages the player turns, and can always skip.
enum StoryScene: Equatable {
    case opening, memory(Int), ending

    var title: String {
        switch self {
        case .opening: "The Lamp in the Small Window"
        case .memory(let i): ["The Dawn Keeper", "The Empty Chair", "The Cold Winter"][min(max(i, 0), 2)]
        case .ending: "Good Morning, Good Night"
        }
    }
    /// The tale without anything the player decided. Prefer `pages(for:)`.
    var pages: [StoryPage] { pages(for: Progress()) }

    func pages(for p: Progress) -> [StoryPage] {
        switch self {
        case .opening: [
            StoryPage(art: .twoKeepers, text: "High above the clouds, the Lantern Isles were never truly dark. Four Great Lanterns saw to that, and nine lamplighters saw to the lanterns."),
            StoryPage(art: .lampsOut, text: "They burned so well that people stopped looking up. One by one the lamplighters found other work. In the end there was only Daka, of Tumblewick in the woods, who had put up a hand when nobody else did. For Thursdays."),
            StoryPage(art: .gloamsRise, text: "Then something vast and bell-shaped drifted over the Skyhearth, and the lanterns went out. Shadows with no light to belong to got up and wandered off. People called them Gloams."),
            StoryPage(art: .wickSetsOut, text: "It happened on Daka's watch, while Daka was asleep at home. In all the village one lamp still burned: the small one in Daka's window. Nobody could say why. Daka set it in the Lantern Key, and opened the door.")]
        case .memory(0): [
            StoryPage(art: .hushAtDawn, text: "The lantern remembers. Once there were two keepers. Old Tallow lit the lamps at dusk. The other, called Hush, came at dawn and put each flame gently to sleep."),
            StoryPage(art: .twoKeepers, text: "They met for one minute at each end of the night, on the top step. Hush brought the quiet. Tallow brought the biscuits.")]
        case .memory(1): [
            StoryPage(art: .emptyChair, text: "The lantern remembers. Every year the isles held a feast for the lamplighters. Nobody thought to set a chair for Hush, who was always up too early to be seen."),
            StoryPage(art: .hushAtDawn, text: "Only Tallow knew there ought to be one. Tallow meant to say so, at the very next feast. Then Tallow was gone, and there was nobody left who knew.")]
        case .memory: [
            StoryPage(art: .coldWinter, text: "The lantern remembers. One long winter Hush came to the Skyhearth, only to be warm. The first flame was so bright, and the bell so cold inside."),
            StoryPage(art: .firstFlame, text: "Hush meant to hold it for a moment. But a flame held too tightly goes out, and a keeper left alone too long forgets their own name.")]
        case .ending: Self.ending(p)
        }
    }

    private static func ending(_ p: Progress) -> [StoryPage] {
        let ember = switch p.choice(.ember) {
        case 0: "Pip does Thursdays now, on a box, because of the height."
        case 1: "On the first clear night eight old lamplighters came home over Tamsin's bridge, following one small lamp. They were very sorry, and very hungry.\(p.has(.rooms) ? " Their beds were already warm." : "")"
        default: "The last coal in Granny Burr's hearth burned all night, and nobody minded whose it was."
        }
        let chair = switch p.choice(.chair) {
        case 0: "At the feast, Hush had the new chair at the head of the table, and sat up very straight in it, and was looked at, and lived."
        case 1: "At the feast, the new chair stood by the door, out of the light. Hush slipped in after the soup. By the pudding, somehow, everybody had moved to that end."
        default: "At the feast there was one more chair. Everybody thought that somebody else had put it there."
        }
        let nib = switch p.choice(.nib) {
        case 0: "Nib said sorry once, properly, and there has been a warm light in the bell ever since."
        case 1: "Nib sleeps in the lamp by night and in the bell by day, and complains about the stairs in between."
        default: "Nib has two homes now, and complains about both."
        }
        var out = [StoryPage(art: .hushRemembers, text: "Hush did not get better all at once. It took soup, and a blanket, and being asked twice. \(nib)"),
                   StoryPage(art: .islesAlight, text: "That night all four Great Lanterns burned, and the Gloams went home to the feet they belonged to. \(ember)")]
        if p.questsDone.contains(QuestID.letter.rawValue) {
            out.append(StoryPage(art: .hushAtDawn, text: "There was a letter, too, nine winters late. Hush read it twice, folded it small, and keeps it where a bell keeps things."))
        }
        if p.has(.star) {
            out.append(StoryPage(art: .islesAlight, text: "In Neverdusk they switch off every sign on Thursdays now, for one hour. People bring blankets to the roofs. Mica charges nothing, and knows the names of all of them."))
        }
        out.append(StoryPage(art: .emptyChair, text: chair + (p.pages.count >= MemoryPage.all.count ? " The biscuits were burnt at the edges. Hush took one bite, and had to go and look at the view for a while." : "")))
        out.append(StoryPage(art: .twoKeepersAgain, text: "Now Daka lights the lamps at dusk, and Hush puts them to bed at dawn. They meet for one minute at each end of the night. And at every feast, on every isle, somebody counts the chairs."))
        return out
    }
}

// MARK: Talk

/// How a line is said. The face, the voice and the little hop follow it.
enum SpeakerMood: Int { case calm, happy, sad, worried, proud, afraid, cheeky, cold }

struct Dialogue: Equatable {
    var speaker: String, text: String, mood: SpeakerMood
    init(_ speaker: String, _ text: String, _ mood: SpeakerMood = .calm) { self.speaker = speaker; self.text = text; self.mood = mood }
    /// Long enough for a ten-year-old to read aloud.
    var seconds: Float { 1.3 + Float(text.count) * 0.052 }
}

/// The three questions that stay answered.
enum ChoiceID: Int, CaseIterable {
    case ember      // who gets the last coal: 0 Pip, 1 the bridge
    case chair      // where the extra chair goes: 0 the head of the table, 1 by the door
    case nib        // what Daka says to Nib: 0 "go and say so", 1 "I would have been scared too"

    var question: Dialogue {
        switch self {
        case .ember: Dialogue("Granny Burr", "I have one live coal left, and two who want it. Pip cannot sleep in the dark. And Tamsin says a bridge without a lamp is a rumour. You are the lamplighter. Who gets it?", .worried)
        case .chair: Dialogue("Granny Oatley", "One more chair, then, for whoever it is we keep forgetting. Where would you want it, dear, if it were you?", .calm)
        case .nib: Dialogue("Nib", "So. That is what I did. You may say something now. Or not. I would understand not.", .sad)
        }
    }
    var options: [String] {
        switch self {
        case .ember: ["Give it to Pip", "Hang it on the bridge"]
        case .chair: ["At the head of the table", "By the door, out of the light"]
        case .nib: ["You left Hush in the cold. Go and say so.", "I would have been scared too."]
        }
    }
    func reply(_ option: Int) -> [Dialogue] {
        switch (self, option) {
        case (.ember, 0): [Dialogue("Pip", "It's MINE? I'll look after it. I'll tell it a story so it doesn't go out.", .happy)]
        case (.ember, _): [Dialogue("Granny Burr", "The bridge it is. Somebody out there is walking home, and does not know yet that you helped.", .proud)]
        case (.chair, 0): [Dialogue("Granny Oatley", "The head of the table! Well. If you have been missed that long, you ought to be looked at properly.", .proud)]
        case (.chair, _): [Dialogue("Granny Oatley", "By the door. Yes. Some folk need to come in sideways. You are a noticing sort of person, Daka.", .happy)]
        case (.nib, 0): [Dialogue("Nib", "Ow. Yes. Right. I will go first, then. If I stop, push.", .worried)]
        case (.nib, _): [Dialogue("Nib", "Would you? ...Budge up. I am going to sit on your shoulder and not say anything for a bit.", .calm)]
        }
    }
}

extension Progress {
    /// The option picked, nil while undecided.
    func choice(_ c: ChoiceID) -> Int? { choices.first { $0 / 10 == c.rawValue }.map { $0 % 10 } }
    func has(_ q: QuestID) -> Bool { questsDone.contains(q.rawValue) }
}

/// Scraps the wind took from three different desks. `order` is when they were written; they are never found that way round.
struct MemoryPage {
    var title: String, hand: String, text: String
    var order: Int
    static let all: [MemoryPage] = [
        MemoryPage(title: "The Rota", hand: "Pinned to a door", text: "MONDAY: Bram. TUESDAY: Bram. WEDNESDAY: nobody, they light themselves by now, don't they? THURSDAY: nobody.\nUnderneath, in small round letters: I can do Thursdays. Daka.", order: 10),
        MemoryPage(title: "Rule One", hand: "Tallow, keeper of dusk", text: "Rule one. Light it as if somebody is lost. Somebody usually is.", order: 2),
        MemoryPage(title: "A Complaint", hand: "G. Burr", text: "To the lamp people. Somebody puts out my porch light every dawn without so much as a knock. It saves me a fortune in oil. Kindly find out who, so that I can be cross with them properly.", order: 7),
        MemoryPage(title: "One Minute", hand: "Tallow, keeper of dusk", text: "We meet twice a day, Hush and I. One minute, on the top step, at each end of the night. Hush brings the quiet. I bring the biscuits.", order: 3),
        MemoryPage(title: "The Lodger", hand: "Hush, keeper of dawn", text: "A moth has moved into my bell. It says it is only here for the warmth. It has said so every day for a year.", order: 5),
        MemoryPage(title: "Nine Good Hands", hand: "Tallow, keeper of dusk", text: "My knees have had enough stairs. I have taught nine of them to light the lamps. I must remember to tell them about Hush. I will do it at the feast.", order: 6),
        MemoryPage(title: "The Feast", hand: "Somebody's diary", text: "Old Tallow went in the night, a week before the feast, with boots on. We lit every lamp we had. In the morning somebody had put them all out, so kindly that not one of them smoked.", order: 8),
        MemoryPage(title: "Two Minutes", hand: "Hush, keeper of dawn", text: "I came for our minute. I waited two. I brought the biscuits myself, this time. I expect Tallow is busy.", order: 9),
        MemoryPage(title: "Day Forty", hand: "Hush, keeper of dawn", text: "The birds have the biscuits now.", order: 11),
        MemoryPage(title: "Things I Am Called", hand: "Hush, keeper of dawn", text: "The wind. A draught. Morning.\nToday a woman at the mill looked right at me and said, thank you, morning. I was very nearly thanked.", order: 12),
        MemoryPage(title: "The Small Window", hand: "Hush, keeper of dawn", text: "There is a small window in the woods with a small lamp in it. I know who is asleep inside that lamp. I leave it burning.", order: 14),
        MemoryPage(title: "Cold", hand: "Hush, keeper of dawn", text: "The bell is cold since the moth went. I do not blame the moth. I would have gone too, if I were not the bell.", order: 13),
        MemoryPage(title: "My Name", hand: "No name", text: "My name is                    \nIt was here yesterday. It starts with a quiet sound.", order: 15),
        MemoryPage(title: "Biscuits", hand: "Tallow, keeper of dusk", text: "In case I forget: flour, butter, honey, a pinch of salt. Hush likes them burnt at the edges. Somebody ought to know that.", order: 4)]
}

// MARK: Side quests

/// New ones go at the end: the numbers are in people's saves.
enum QuestID: Int, CaseIterable, Codable {
    case spectacles, shadow, letter, caps, race, buns, chime
    case round, trail                       // Tumblewick
    case power, courier, daylight, star     // Neverdusk, with `caps`, the pirate radio
    case ship, knots                        // Galehitch
    case rooms, clock                       // the Skyhearth
}

struct QuestInfo {
    var title: String, giver: String, region: Int
    var journal: String, epilogue: String       // journal entry while it runs, and once it is over
    var steps: Int                              // things to find, hit or catch
    var hints: [String]                         // [while searching, when all is found]
    var hearts = 0, glimmers = 0
    var reward: String, item: KeyItem? = nil
    var offer: [Dialogue], waiting: [Dialogue], thanks: [Dialogue]
    var after: [QuestID] = [], notYet: [Dialogue] = []      // has to wait for these, and says so
}

extension QuestID {
    var info: QuestInfo {
        func d(_ s: String, _ t: String, _ m: SpeakerMood = .calm) -> Dialogue { Dialogue(s, t, m) }
        switch self {
        case .spectacles: return QuestInfo(
            title: "Two Bits of Glass", giver: "Old Tamsin", region: 0,
            journal: "Old Tamsin built a whole bridge and cannot find her spectacles. She has looked everywhere, except the places she has not.",
            epilogue: "They were on her head. They had been on her head the entire time.", steps: 3,
            hints: ["Rummage in the bushes around the village", "Go back to Old Tamsin and look at her carefully"], glimmers: 15,
            reward: "The Sun Lens, and 15 glimmers. The more you find, the more the wardrobe opens.", item: .sunLens,
            offer: [d("Old Tamsin", "I have lost my spectacles. I built a whole bridge, and I cannot find two bits of glass.", .worried),
                    d("Old Tamsin", "I was rummaging in the bushes this morning. Would you look? I would, but, well. Spectacles.", .calm)],
            waiting: [d("Old Tamsin", "Any luck? They are round. There are two of them. They are joined in the middle.", .calm)],
            thanks: [d("Nib", "Daka. Look up. No, further. On her head.", .cheeky),
                     d("Old Tamsin", "Well! No wonder the sky has looked so sharp all day.", .happy),
                     d("Old Tamsin", "Take my big lens, then. It was Grandmother's. She used it to look up at whoever was out there at dawn. Point it at something that does not like to be seen.", .proud)])
        case .shadow: return QuestInfo(
            title: "A Shy Shadow", giver: "Pip", region: 0,
            journal: "Every shadow in the village walked off when the lantern went out. Pip's did not go far. It is just shy. If you take its hand it will come along, but it has short legs.",
            epilogue: "Pip was not cross. Pip had only been scared without it. Nib had something in his eye.", steps: 1,
            hints: ["Find the small shadow up on the orchard isle", "Lead the small shadow home to Pip. Not too fast"], hearts: 1,
            reward: "One more heart.",
            offer: [d("Pip", "Daka! Daka! My shadow ran away. It isn't a bad one. It's just shy.", .sad),
                    d("Pip", "It likes high places with trees. If you hold its hand it'll follow you. Don't go too fast, it's got little legs. It's got MY legs.", .worried)],
            waiting: [d("Pip", "Did you look where the pink trees are?", .worried)],
            thanks: [d("Pip", "You came back! I'm not cross. I was only scared without you.", .happy),
                     d("Nib", "I have something in my eye. It is smoke. I am mostly smoke.", .sad)])
        case .letter: return QuestInfo(
            title: "Nine Winters Late", giver: "Miller Oat", region: 0,
            journal: "Miller Oat's wife Fenna once wrote to whoever it is that puts out the lamps. He never knew where to post it. It will have to go all the way up.",
            epilogue: "Dear whoever you are. Thank you for leaving the mill till last. I always got to the end of the chapter. Yours, Fenna Oat.", steps: 1,
            hints: ["Carry Fenna's letter up to the Skyhearth", "Give the letter to Hush"], glimmers: 30,
            reward: "30 glimmers, tucked in the envelope for postage.",
            offer: [d("Miller Oat", "My Fenna wrote a letter once, to whoever puts out the lamps. She liked to read late. She said they always did ours last.", .calm),
                    d("Miller Oat", "I never knew where to post it. That is nine winters now, and she is gone, and it is still on the shelf. You are going up. Would you take it?", .sad)],
            waiting: [d("Miller Oat", "No hurry with the letter. It has had practice at waiting.", .calm)],
            thanks: [d("The Letter", "Dear whoever you are. Thank you for leaving the mill till last. I always got to the end of the chapter. Yours, Fenna Oat.", .calm),
                     d("Hush", "She read so slowly. I used to wait for her to turn the page.", .sad)])
        case .caps: return QuestInfo(
            title: "Four Notes Short", giver: "Aunt Static", region: 1,
            journal: "Aunt Static runs the only station in Neverdusk that sells nothing. Her four loudspeakers know an old tune and have lost the order of it. Listen, then tap them the way they sing.",
            epilogue: "Somebody used to hum it over the roofs, just before morning. Static had it on tape and never knew whose it was. Nib knew every note.", steps: 5,
            hints: ["Listen to the loudspeakers, then tap them in the same order", "Tell Aunt Static she is on the air"], glimmers: 25,
            reward: "The Tuning Fork, 25 glimmers, and a tune you will not get rid of.", item: .tuningFork,
            offer: [d("Aunt Static", "You are listening to nothing in particular, with me, Aunt Static. Current on, valve in, and four loudspeakers that will not agree on a tune.", .cheeky),
                    d("Aunt Static", "I taped it off this roof years ago, before the signs got loud. Sit. Listen. Then tap them the way they sang it. If they crackle, you were wrong.", .calm)],
            waiting: [d("Aunt Static", "Dead air, dear. Nothing is worse than dead air. Listen once more.", .calm)],
            thanks: [d("Aunt Static", "There! That is the whole of it. Somebody hummed that up here every morning, and I never once leaned out to see who.", .calm),
                     d("Nib", "I know that one. I mean. It is catchy.", .worried),
                     d("Aunt Static", "Take my tuning fork. It only knows one note, but it is a true one. Hold it up to that poor voice at the gate. A thousand loudspeakers, and not one of them ever asked her how she was.", .sad)],
            after: [.power, .courier],
            notYet: [d("Aunt Static", "I would love to talk, but I am off the air. No current, for one: ask Odalie Broth, she is cooking in the dark. And no valve. Ines had it. Then Ines's drone had it. Then nobody did.", .worried)])
        case .race: return QuestInfo(
            title: "Faster Than Thistledown", giver: "Tansy Thistledown", region: 2,
            journal: "Tansy was the fastest post on the isles until the wind went bad. She has thrown a line of thistledown all round her landing. Catch every puff before it settles.",
            epilogue: "Nobody had outrun Tansy's thistledown since Tansy did. She took it very well, for her.", steps: 10,
            hints: ["Catch every puff before they settle", "Tell Tansy"], glimmers: 25,
            reward: "25 glimmers.",
            offer: [d("Tansy Thistledown", "Fast, are you? My thistledown is faster. Ten puffs, all the way round my landing. Catch them before they settle.", .cheeky),
                    d("Tansy Thistledown", "Ready? Do not say ready. Go!", .happy)],
            waiting: [d("Tansy Thistledown", "They settled! Breathe out, shake your boots, and off you go again.", .cheeky)],
            thanks: [d("Tansy Thistledown", "Ten out of ten! I carried every letter on these isles, you know, till the wind turned. You would have made a good post.", .happy)])
        case .buns: return QuestInfo(
            title: "The Dough Also Rises", giver: "Pell the Baker", region: 2,
            journal: "Pell bakes for every ship in the harbour. This morning's dough took one sniff of storm air and rose. And rose. And left. Five buns are at large above the Long Table.",
            epilogue: "All five, slightly dented. Dented buns are the best ones. They have had adventures.", steps: 5,
            hints: ["Catch or bop the buns drifting over the Long Table", "Tell Pell the buns are home"], glimmers: 20,
            reward: "20 glimmers, still warm.",
            offer: [d("Pell the Baker", "My dough took one sniff of that storm air and rose. And rose. And LEFT.", .worried),
                    d("Pell the Baker", "Five buns, lamplighter! Bop them gently. They are sensitive.", .worried)],
            waiting: [d("Pell the Baker", "I can see one from here. It is mocking me.", .sad)],
            thanks: [d("Pell the Baker", "Five! Slightly dented. Dented buns are the best ones. They have had adventures.", .happy)])
        case .chime: return QuestInfo(
            title: "The Morning Chime", giver: "Old Bramwick", region: 2,
            journal: "Bramwick's father hung a chime that rang by itself every dawn. When the gale came, its three brass tongues blew off along the harbour road.",
            epilogue: "It rang by itself because somebody brushed past it on the way to put out the lamps. Bramwick used to be Monday. And Tuesday.", steps: 3,
            hints: ["Find the three brass tongues along the harbour road", "Hang the tongues on the chime by the Great Lantern"], hearts: 1,
            reward: "One more heart.",
            offer: [d("Old Bramwick", "That post there is my father's chime. It rang by itself every dawn, and we never once asked why.", .calm),
                    d("Old Bramwick", "Its three tongues blew off in the gale. They will be along the harbour road. My knees are sixty-one years too old for it.", .calm)],
            waiting: [d("Old Bramwick", "Three tongues. Brass. If you hear a small rude clank underfoot, that is one.", .cheeky)],
            thanks: [d("Old Bramwick", "Hear that? I was a lamplighter once. Mondays and Tuesdays. I stopped, because they seemed to light themselves.", .sad),
                     d("Old Bramwick", "They do not light themselves, do they.", .calm)])
        case .round: return QuestInfo(
            title: "The Thursday Round", giver: "Linnet Reed", region: 0,
            journal: "Five porch lamps in Tumblewick have been dark since the Great Lantern went out. It is not much of a round. It is Daka's round.",
            epilogue: "Five lamps, and the baby slept, and so did everybody within earshot of the baby. Linnet walked home playing.", steps: 5,
            hints: ["Light the five porch lamps along the lanes", "Tell Linnet the way home is lit"], glimmers: 15,
            reward: "15 glimmers, and a village that can see its own feet.",
            offer: [d("Linnet Reed", "You are up! Good. I play for the dancing at the mill, and I walk home after, and I have now walked into the same tree three times.", .cheeky),
                    d("Linnet Reed", "The porch lamps are out. All five. You are the lamplighter, aren't you? Go and be one. Touch them with your Lantern Key.", .calm)],
            waiting: [d("Linnet Reed", "Still dark by somebody's door. I would know. I have the bruise.", .cheeky)],
            thanks: [d("Linnet Reed", "Look at that. You can see where the lane goes. It goes home! I always suspected it.", .happy),
                     d("Dob Nettle", "Shh. She's asleep. She's asleep! The light came in at the window and she just... shh.", .happy)])
        case .trail: return QuestInfo(
            title: "The Jackdaw Is Not Sorry", giver: "Hazel Thorne", region: 0,
            journal: "A jackdaw has had Hazel's basket. It carries off whatever shines, and drops it as soon as it sees something better. The shears were the last thing in the basket, and the shiniest.",
            epilogue: "One glove, one ball of twine, one thimble, one pair of shears. The jackdaw kept the basket. It has eggs in it.", steps: 3,
            hints: ["Follow what the jackdaw dropped, towards the Low Hollow", "Tell Hazel what you found"], glimmers: 15,
            reward: "15 glimmers, and first pick of the plums.",
            offer: [d("Hazel Thorne", "I lay the hedges here. Or I did, until a jackdaw went off with my basket. It drops things when it gets bored, and it gets bored a lot.", .worried),
                    d("Hazel Thorne", "It was making for the Low Hollow, past your door. Glove first, I should think, then the twine. Follow the crumbs, and you will find my shears.", .calm)],
            waiting: [d("Hazel Thorne", "Look on the ground, then look a bit further on. That is all tracking is.", .calm)],
            thanks: [d("Hazel Thorne", "My good glove! And the shears you keep, for now. There is a hedge up at the gate that has had nobody in years. It frightens people. It never used to be a frightening sort of hedge.", .sad)])
        case .power: return QuestInfo(
            title: "The Dark Block", giver: "Odalie Broth", region: 1,
            journal: "One block of Neverdusk has no current. The big signs drink it all. Three switches will bring it back, if all three are on before the first one trips.",
            epilogue: "The stalls have light, the soup has steam, and one very large sign for teeth has gone a bit dim. Nobody has complained.", steps: 3,
            hints: ["Throw all three street switches before the first one trips", "Tell Odalie her block is lit"], glimmers: 20,
            reward: "20 glimmers, and the good bowl.",
            offer: [d("Odalie Broth", "Mind the step. I would show you the step, but there is no light. A whole street of signs, love, and I am chopping leeks by feel.", .worried),
                    d("Odalie Broth", "Three switches on this block. They trip if you dawdle. I have the knees for one. Have you the knees for three?", .cheeky)],
            waiting: [d("Odalie Broth", "Heard it click off again. Work out the way round first, then run it. Same as a busy night.", .calm)],
            thanks: [d("Odalie Broth", "Look at the steam! I had forgotten it does that. Sit down. Eat. You have a home, and somebody in it worries about you, I can tell by the scarf.", .happy)])
        case .courier: return QuestInfo(
            title: "Button Knows the Way", giver: "Ines Parcel", region: 1,
            journal: "Ines's courier drone is called Button. It has flown off with a glass valve and will not come when it is called. It does look back, though, to see who is following.",
            epilogue: "Button was not lost. Button was delivering. It had only wanted somebody to go along.", steps: 1,
            hints: ["Follow Button over the roofs. It waits when you fall behind", "Tell Ines where Button went"], glimmers: 20,
            reward: "20 glimmers, signed for.",
            offer: [d("Ines Parcel", "Forty drops a night, and my drone picks tonight to have feelings. It has a glass valve on board. For the radio lady.", .worried),
                    d("Ines Parcel", "Do not chase it. It thinks that is a game. Just go where it goes.", .calm)],
            waiting: [d("Ines Parcel", "Round light, two rotors, looks guilty. It never goes far without looking back.", .calm)],
            thanks: [d("Ines Parcel", "Straight to the right door. It knew all along. I have been so busy being quick that I never looked where it was looking.", .calm)])
        case .daylight: return QuestInfo(
            title: "Daylight, Slightly Used", giver: "Vero Umber", region: 1,
            journal: "Somebody in Neverdusk is selling daylight in jars. Vero painted signs by hand for forty years and does not like a lie in good lettering. Three empty jars should lead to whoever fills them.",
            epilogue: "There was nothing in the jars but a lamp-end and a label. People bought them anyway, and held them, and felt better. Gladwyn used to be Wednesday.", steps: 3,
            hints: ["Look for empty daylight jars on the way through the city", "Have a word with Gladwyn Fairweather, beside the bellows chest"], hearts: 1,
            reward: "One more heart.",
            offer: [d("Vero Umber", "See this label? GENUINE DAYLIGHT. That is a lovely letter G, and a wicked thing to do with it.", .worried),
                    d("Vero Umber", "He leaves empties behind him, further in. Find out who it is. Be kind about it. Nobody letters like that who was not proud of something once.", .calm)],
            waiting: [d("Vero Umber", "Little jar, cork, handsome G. You cannot miss it. That is the trouble with good signs.", .cheeky)],
            thanks: [d("Gladwyn Fairweather", "Ah. You have found my empties. There is no daylight in them. There never was. I scrape out old lamps, for the glow.", .worried),
                     d("Gladwyn Fairweather", "I was a lamplighter. Wednesdays. Nobody noticed when I stopped, so I thought: I shall sell it to them, then. They will notice that.", .sad),
                     d("Gladwyn Fairweather", "Here. This is the last real one. I could never bring myself to put a price on it.", .calm)])
        case .star: return QuestInfo(
            title: "One Star, Please", giver: "Mica", region: 1,
            journal: "Mica is nine and mends things nobody asked her to mend. She has read about stars. Four big signs stand between her roof and the sky, and each of them has a switch.",
            epilogue: "It went quiet, and then it went dark, and then somebody down in the street said: oh.", steps: 4,
            hints: ["Switch off the four signs around Mica's roof", "Look up with Mica"], hearts: 1,
            reward: "One more heart, and the whole sky.",
            offer: [d("Mica", "I fixed a toaster and it was a radio. Do you want it? Also have you ever seen a star? A real one? I only want to see one.", .cheeky),
                    d("Mica", "It's the signs. They're too loud to see past. I'm not tall enough for the switches. You're a bit tall.", .calm)],
            waiting: [d("Mica", "There's still one shouting. I can tell with my eyes shut.", .worried)],
            thanks: [d("Mica", "Oh. There's... that's more than one. That's more than one!", .happy),
                     d("Nib", "They have been there the entire time. They are extremely patient.", .calm)])
        case .ship: return QuestInfo(
            title: "Raising the Patience", giver: "Captain Marrow", region: 2,
            journal: "The Patience was the first ship in Galehitch and is the last one still on the ground. The gale has knocked the breath out of her. Three lift-bags, three brass mouths, and somebody with a pair of bellows.",
            epilogue: "She went up like a sigh. Captain Marrow said it was the dust in her eye, and there was no dust.", steps: 3,
            hints: ["Fill the three lift-bags on the quay with the Gust Bellows", "Tell Captain Marrow her ship is up"], glimmers: 30,
            reward: "30 glimmers, and your name in the ship's log, spelled right.",
            offer: [d("Captain Marrow", "There she sits. The Patience. Thirty years in the air, and one night of that gale put her on her belly.", .sad),
                    d("Captain Marrow", "Those are her lift-bags, on the quay. She only wants breath. You have bellows. I have a ship. Shall we stop standing about?", .calm)],
            waiting: [d("Captain Marrow", "Point the nozzle at the brass mouth and hold it. She will tell you when she is full. She creaks.", .calm)],
            thanks: [d("Captain Marrow", "Up she comes. Hear that? That is every rope on her saying good morning at once.", .happy),
                     d("Captain Marrow", "When this is over I shall sail round and fetch every lamplighter who ever walked off the job. You only have to leave a light on for me.", .proud)])
        case .knots: return QuestInfo(
            title: "Three Knots in the Wind", giver: "Corin Latch", region: 2,
            journal: "Sailors tie a bad wind into a rope, and undo it when it has calmed down. Corin was scared of the storm and tied up three good ones by mistake. They would like to be let out.",
            epilogue: "One went off to dry the washing, one went off to turn a mill, and one stayed and ruffled Corin's hair.", steps: 3,
            hints: ["Undo the three knotted ropes along the harbour road", "Tell Corin the winds are not cross"], glimmers: 25,
            reward: "25 glimmers, and a following wind.",
            offer: [d("Corin Latch", "Don't tell the captain. I tied up the wind. You can, you know, you do it in a rope. I only meant the bad one.", .afraid),
                    d("Corin Latch", "I got three nice ones instead. And now the bad one's got nobody to talk it round. They're on the bollards up the road. I'm too scared to undo them.", .worried)],
            waiting: [d("Corin Latch", "They hum a bit if you listen. That's how you know which rope.", .calm)],
            thanks: [d("Corin Latch", "It went right past me! It wasn't cross at all. It was just... wind.", .happy)])
        case .rooms: return QuestInfo(
            title: "Nine Small Rooms", giver: "Nib", region: 3,
            journal: "There are nine guest rooms off the stair, one for each lamplighter, so that nobody had to walk home in the dark. The lamps have been cold for years. The names are still on the doors.",
            epilogue: "Nine lamps, nine beds, one blanket short. The ninth door already said Daka. Somebody had painted it very neatly, and told nobody.", steps: 9,
            hints: ["Light the lamps of the nine guest rooms", ""], hearts: 1,
            reward: "One more heart.",
            offer: [d("Nib", "These were the guest rooms. Nine of them, one each. Hush turned the beds down every evening, in case. Could we...? It will not take long.", .sad)],
            waiting: [], thanks: [d("Nib", "All nine. Now, if anybody comes, they will know that they were expected.", .calm)])
        case .clock: return QuestInfo(
            title: "A Minute to Dawn", giver: "Nib", region: 3,
            journal: "The great clock of the sky has stood at one minute to dawn since Hush stopped winding it. It has three weights. Each of them wants pulling up.",
            epilogue: "It did not strike. It only breathed in, the way you do before you say good morning.", steps: 3,
            hints: ["Pull up the three weights of the sky clock", ""], glimmers: 30,
            reward: "30 glimmers, out of the works.",
            offer: [d("Nib", "It stopped at one minute to dawn. That was their minute. Hush never could bear to let it finish.", .sad)],
            waiting: [], thanks: [d("Nib", "Listen. It has not gone tick for nine years. ...There.", .happy)])
        }
    }
}

/// What the music should be doing: `World.scoreMood`, handed to `AudioDirector.update`.
enum ScoreMood { case explore, danger, boss, story }


// MARK: The three on the gate road

/// Who holds each gate, and why. Hush gave every one of them something to do in the last quiet minute of the night. When the light went, they went on doing it.
struct GuardianTale {
    var name: String, was: String                   // what the health bar says, and the journal's word on them
    var waking: [Dialogue], released: [Dialogue]
    var shrug: String                               // Nib, when a blow does nothing; %@ is what is missing
    var foreshadow: [String: Dialogue]              // villager name -> what they noticed
}

extension Guardian {
    var tale: GuardianTale {
        func nib(_ t: String, _ m: SpeakerMood = .worried) -> Dialogue { Dialogue("Nib", t, m) }
        switch self {
        case .meadow: return GuardianTale(
            name: "The Hedgeward", was: "The hedge at the end of the village road. Hush trimmed it every dawn, a snip here and a snip there, and told it that it was a good hedge.",
            waking: [nib("The lantern woke the gate. It has woken what was asleep on the gate, too."),
                     nib("That is the Hedgeward. That is a HEDGE, Daka. Hush used to trim it every morning. Nobody has, for a very long time.", .afraid)],
            released: [Dialogue("The Hedgeward", "...rustle.", .calm), nib("There. Short back and sides. Look at it. It is only a hedge that wanted somebody to come.")],
            shrug: "It just grows back! We need the %@ for this. We can go and look. It is a hedge. It will wait.",
            foreshadow: ["Hazel Thorne": Dialogue("Hazel Thorne", "A hedge like that is all root. Cut the roots with good shears, and the rest will listen to you.", .calm),
                         "Granny Burr": Dialogue("Granny Burr", "The hedge at the end of the road has not been cut in an age. It got into my washing. It is still in my washing.", .cheeky),
                         "Old Tamsin": Dialogue("Old Tamsin", "Something by the gate moves when you look away, and stops when you look. Good strong light is what it wants. Good strong light, and a proper look.", .worried),
                         "Orrin Clay": Dialogue("Orrin Clay", "Thorns as thick as my arm. My kiln charm would see to those, if it had not gone up the chimney. It came down on the little sky isle, over the spring. I can see it glowing at night.", .worried),
                         "Pip": Dialogue("Pip", "The gate hedge growled at me. I growled back. Then I went home.", .proud),
                         "Miller Oat": Dialogue("Miller Oat", "That hedge used to be the neatest thing in the wood. I never did see who did it. I should have asked.", .sad)])
        case .grotto: return GuardianTale(
            name: "The Murmur", was: "A singer, once, with a small warm voice. Every dawn Hush hummed five notes and she sang them back over the roofs. Somebody taped it. A thousand loudspeakers played it round and round, until there was more loop than singer.",
            waking: [nib("Hear that? That is the song off every loudspeaker in the city. Only this time there is somebody in it.", .sad),
                     nib("They looped her until she forgot where the end was. Do not trust your eyes in that smog. Most of her is echo.")],
            released: [Dialogue("The Murmur", "Is that the end of the song? I had forgotten that it had one. ...Is it morning?", .calm), nib("It will be. We are on our way to see about it.", .calm)],
            shrug: "That was not the real one! That was a loudspeaker's idea of her! We need the %@. We can go back for it. Echoes are patient.",
            foreshadow: ["Aunt Static": Dialogue("Aunt Static", "That voice off the loudspeakers was a girl called Maren. She sang on this roof. They only wanted four bars of her, and they never let her have the fifth.", .sad),
                         "Kit Sparrow": Dialogue("Kit Sparrow", "The smog by the east gate sings. I climb for a living, and I will not climb there. Bring wind. Bring a lot of it.", .afraid),
                         "Odalie Broth": Dialogue("Odalie Broth", "She used to come by for soup, that singer. Extra ginger. Now I hear her out of forty speakers, and none of them ever gets hungry.", .sad),
                         "Vero Umber": Dialogue("Vero Umber", "I painted her name once. Real gold leaf. They put a screen over it the same week.", .sad),
                         "Mica": Dialogue("Mica", "If you hum at the loudspeakers, they hum the same thing back. If you hum at HER, she stops for a second. Like she's trying to remember you.", .worried)])
        case .cliffs: return GuardianTale(
            name: "Old Bluster", was: "The storm kite from the end of the longest pier. Every dawn Hush held its string and asked which way the wind was going, and every dawn it was very proud to know. One morning nobody was holding on.",
            waking: [nib("Hold on to your hat. That is the old storm kite, off the long pier.", .afraid),
                     nib("Nobody has held its string for years. So it is making the wind up, and shouting it at people.")],
            released: [Dialogue("Old Bluster", "North by north-east. Light airs. Clearing towards dawn.", .proud), nib("Thank you. That is just what we wanted to know.", .calm)],
            shrug: "The wind just throws us off! We need the %@. We can go and find it. It is not as if the weather is going anywhere.",
            foreshadow: ["Hesper Loom": Dialogue("Hesper Loom", "I sewed that kite. Good silk. It is not wicked, it has only lost its string. You will want the old storm vane on your back. It blew up onto the high ledge, past the lift.", .calm),
                         "Tansy Thistledown": Dialogue("Tansy Thistledown", "The gale at the end of the long pier is not weather. Weather does not sulk.", .worried),
                         "Old Bramwick": Dialogue("Old Bramwick", "The old kite has lost its string and gone mad with the wind. You want a storm vane on your back for that. Points into it. Keeps your boots down.", .worried),
                         "Captain Marrow": Dialogue("Captain Marrow", "When it has blown itself out it drops low. That is when to throw something. I have had thirty years to notice.", .calm),
                         "Pell the Baker": Dialogue("Pell the Baker", "The wind up there stole a tray of buns, and then it LAUGHED.", .worried)])
        }
    }
}

extension KeyItem {
    /// Where to look, and what Nib says when it turns up.
    var hint: String {
        switch self {
        case .gardenShears: "Hazel Thorne's shears went with the jackdaw. Look in the Low Hollow, east of Daka's door"
        case .sunLens: "Old Tamsin owns a big lens. She has lost something of her own"
        case .emberCharm: "Orrin Clay's kiln charm came down on the little sky isle, over the spring"
        case .tuningFork: "Aunt Static has one, up on the radio roof. She is off the air until the block has current and her valve turns up"
        case .stormVane: "It blew onto the high ledge, past the top of the harbour lift"
        }
    }
    var found: String {
        switch self {
        case .gardenShears: "Shears! I knew somebody who had a pair like these. I knew... never mind. Mind your fingers."
        case .sunLens: "Do not look at the sun through it. Do not look at me through it either. I am mostly soot."
        case .emberCharm: "Ooh. That is a WARM one. I could live in that. I am only saying."
        case .tuningFork: "One note, and it means it. I have known people like that."
        case .stormVane: "It points into the wind. Most of us point the other way. Well done, little vane."
        }
    }
}

// MARK: Tuppence

/// Mends anything, thanks nobody, and is on every isle before you are.
enum Tinker {
    static let name = "Tuppence"
    static func lines(_ p: Progress, region: Int) -> [Dialogue] {
        func say(_ t: String, _ m: SpeakerMood = .calm) -> Dialogue { Dialogue(name, t, m) }
        if p.finished || p.litLanterns.contains(3) { return [say("I mended a bell once. Would not take a glimmer for it. It said thank you so quietly that I thought it was the wind. Tell Hush the crack is still under guarantee.", .happy)] }
        var out: [Dialogue] = []
        switch region {
        case 0: out = [say("Tuppence. Tinker. You bring me glimmers, I make your things better. That is called money. We have all agreed to pretend that it makes sense.", .cheeky),
                       say("That Lantern Key rattles. A rattle is just an improvement asking for fifteen glimmers.", .cheeky)]
        case 1: out = [say("How did I get here before you? I left earlier. It is a good trick. Hardly anybody uses it, least of all here.", .cheeky),
                       say("Glimmers are seeds, you know. Light that somebody dropped, waiting to be somewhere. Nobody in this city has bent down for one in years.")]
        case 2: out = [say("Windy. I have lost two spoons and an opinion. What can I sell you?", .cheeky),
                       say("I came through here the year of the long winter. There was a big old bell with a crack in it, shaking. I mended it, and I went on my way. I have thought about that since. I could have stayed for tea.", .sad)]
        default: out = [say("This is as far as I go. It is very quiet up here. Buy something, so that I can say I helped.", .worried)]
        }
        if p.purse < Upgrade.prices[0] { out.append(say("You are a bit short of glimmers. They roll into corners. Bop a Gloam, they are full of them.", .calm)) }
        return out
    }
}

// MARK: Nib's asides

/// Said once each, with long gaps between them.
enum Aside: Int, CaseIterable {
    case gloam, thornback, wispmoth, hurt, firstPage, allPages, item, grotto, cliffs, hearth, idle, tinker, short, rich
    var line: Dialogue {
        func nib(_ t: String, _ m: SpeakerMood = .calm) -> Dialogue { Dialogue("Nib", t, m) }
        return switch self {
        case .gloam: nib("Do not hate them. That one is probably somebody's elbow.", .cheeky)
        case .thornback: nib("When it stamps, step sideways. When it is on its back, be quick. That is all I know about thornbacks. It is also all I want to know.", .worried)
        case .wispmoth: nib("No relation.", .cheeky)
        case .hurt: nib("Pink petals, Daka. Look for pink petals. I will do the worrying.", .worried)
        case .firstPage: nib("That is somebody's handwriting. The wind has been emptying desks. Keep it. I am sure it is nothing.", .worried)
        case .allPages: nib("That is all of them. You know what I did now, don't you. I think you knew before.", .sad)
        case .item: nib("Every one of the big sad things was somebody's friend once. It helps to bring them something they remember.")
        case .grotto: nib("All these lights, and I am a moth, and I do not want to go near one of them. That ought to tell somebody something.", .worried)
        case .cliffs: nib("If I blow away, I was never really a moth person anyway. A person moth. Hold still, I am getting in your collar.", .worried)
        case .hearth: nib("I used to know these steps. There are ninety-nine. I counted them twice, going down. It was never this quiet.", .sad)
        case .idle: nib("Take your time. The dark is not going anywhere. That is rather the trouble with it.", .cheeky)
        case .tinker: nib("She never says how she gets about. I asked. She charged me.", .cheeky)
        case .short: nib("We could turn back for what we missed. I would call it a plan. Plans sound better.", .calm)
        case .rich: nib("You are jingling. Tuppence is on every isle, you know. Spend it before we are both deaf.", .cheeky)
        }
    }
}

/// Hazel's errand can end before the shears are found: they lie a little further on than the last crumb.
extension QuestID {
    private func shearsLeft(_ p: Progress) -> Bool { self == .trail && !p.keyItems.contains(.gardenShears) }

    func thanks(_ p: Progress) -> [Dialogue] {
        guard shearsLeft(p) else { return info.thanks }
        return [Dialogue("Hazel Thorne", "My good glove! No shears, though? Then you stopped one crumb early. Try the pool, down in the Low Hollow. Keep them when you find them. There is a hedge up at the gate that has had nobody in years.", .sad)]
    }

    func epilogue(_ p: Progress) -> String {
        shearsLeft(p) ? "One glove, one ball of twine, one thimble. The shears were shinier, so they went further: look by the pool in the Low Hollow. The jackdaw kept the basket. It has eggs in it." : info.epilogue
    }
}
