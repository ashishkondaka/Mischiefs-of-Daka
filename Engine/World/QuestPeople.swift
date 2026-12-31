/// Who lives on the isles, and what they talk about when nothing particular is going on.
extension StoryScene {
    /// The nine doors off the stair of the Skyhearth: whose they were, and what Nib remembers. In the order of `QuestPlaces.Hearth.rooms`.
    static let guests: [(name: String, line: String)] = [
        ("Bramwick", "Bramwick. Mondays and Tuesdays. Snored. We could hear it in the bell."),
        ("Gladwyn", "Gladwyn. Wednesdays. He used to letter the doors. Look at that G."),
        ("Long Edda", "Long Edda. Never needed the ladder. Always said so."),
        ("Little Edda", "Little Edda. Needed the ladder. Never said so."),
        ("Tobit", "Tobit. He was afraid of the dark, and he came anyway. I liked Tobit best."),
        ("Sister Plum", "Sister Plum. Left jam. There is still jam. I would not."),
        ("Rook", "Rook. Hardly talked. Whistled on the stairs, so that Hush would know somebody was coming."),
        ("Marnie", "Marnie. She left a note on the pillow: sorry, back soon. That was eleven years ago."),
        ("Daka", "And this one... It says Daka. It is new paint. Hush, you old bell. You had it ready.")]

    static func villagerLines(_ name: String, lit: Set<Int>) -> [String]? {
        var p = Progress(); p.litLanterns = lit
        return villagerLines(name, p)?.map(\.text)
    }

    /// News: what has changed since. Nil when nothing has.
    static func villagerLines(_ name: String, _ p: Progress) -> [Dialogue]? {
        let n = p.litLanterns.count, all = p.litLanterns.contains(3), peak = p.litLanterns.contains(2), city = p.litLanterns.contains(1)
        var out: [Dialogue] = []
        func say(_ lines: (String, SpeakerMood)...) -> [Dialogue] { lines.map { Dialogue(name, $0.0, $0.1) } }
        switch name {
        // Tumblewick
        case "Granny Burr":
            if all { return say(("Four lanterns! I can see my own knitting again. It is dreadful. I love it.", .happy), ("So that is who kept turning off my porch light. I wrote a very cross letter once. I am going to write another one, and it will start with Thank You.", .calm)) }
            if n >= 1 { out += say(("There she glows! My shadow came straight home and sat down by the door, as if nothing had happened.", .happy), ("Mind yourself out there, Daka. It gets stranger past the gate.", .worried)) }
            if p.choice(.ember) == 0 { out += say(("Pip has not left that lamp alone since. It has a name now. It is called Gerald.", .cheeky)) }
            if p.choice(.ember) == 1 { out += say(("I can see the bridge lamp from my kitchen. I keep the kettle half full, in case.", .calm)) }
        case "Pip":
            if all { return say(("You made friends with a GIANT BELL. Can I hold the Lantern Key? Just a second?", .happy), (p.choice(.ember) == 0 ? "I'm doing Thursdays now. You can still do the other ones." : "When I'm big I'm going to do Thursdays.", .proud)) }
            if p.choice(.ember) == 0 { out += say(("I'm not scared of the dark any more. I'm keeping it company.", .proud)) }
            if p.choice(.ember) == 1 { out += say(("I can see the bridge lamp if I stand on the bed. So that's sort of mine too.", .calm)) }
            if p.has(.shadow) { out += say(("We practised waving. My shadow is better at it than me.", .happy)) }
            if n >= 1 { out += say(("I saw it light up! Whoosh! I did the swing at the same time, so I helped.", .happy)) }
        case "Old Tamsin":
            if all { return say(("Grandmother was right! She used to say there were two of them, and everybody told her to have a lie down.", .happy)) }
            if p.has(.spectacles) { out += say(("I can see the whole bridge from here. One plank is crooked. Nobody told me one plank was crooked.", .worried)) }
            if n >= 1 { out += say(("You put that ember pouch to good use. I have not sneezed since.", .happy), ("My grandmother spoke of a second keeper, one who came at dawn. We never did learn the name. I am ashamed to say we never asked.", .sad)) }
        case "Miller Oat":
            if p.has(.letter) { return say(("You found them. And they knew what chapter she was on. ...Excuse me, lamplighter. There is flour in my eye.", .sad)) }
            if peak { return say(("Feel that? A proper wind, all the way from the harbour!", .happy)) }
            if n >= 1 { out += say(("Warm air off the lantern, and she turns twice as fast. Good old mill.", .happy), ("Fenna would have liked you. She liked anybody who carried a lamp and did not say why.", .calm)) }
        case "Hazel Thorne":
            if all { return say(("I have shown that hedge of yours to the apprentices. I told them: that is what somebody looks like when you come back.", .proud)) }
            if n >= 1 { out += say(("I went up and gave the old hedge a brush. It leaned on me. It weighs four tons. I did not say a word.", .happy)) }
        case "Orrin Clay":
            if all { return say(("Nine cups with nine handles, for nine lamplighters. And one with a bell on it. That one was hard.", .proud)) }
            if p.keyItems.contains(.emberCharm) { out += say(("You have my kiln charm. Good. A thing like that wants to be out seeing the world. I shall stoke by hand.", .calm)) }
            if n >= 1 { out += say(("The clay is behaving again. Clay knows when the evenings are right.", .happy)) }
        case "Linnet Reed":
            if all { return say(("I have worked out your tune. It goes up, and has second thoughts, and goes up again. And there is a slow one that fits underneath, as if they had always been a pair.", .happy)) }
            if p.has(.round) { out += say(("I timed it. Mill to my door, eleven minutes, and not one tree.", .happy)) }
            if n >= 1 { out += say(("I shall go and see that city you came through, one of these days. Then I shall come home and be unbearable about it.", .cheeky)) }
        case "Dob Nettle":
            if all { return say(("She took a step! Towards the lamp. Everybody takes their first step towards something. I am going to go and lie down now.", .happy)) }
            if p.has(.round) { out += say(("Seven hours. SEVEN. I woke up twice just to check that I was asleep.", .happy)) }
        // Neverdusk
        case "Odalie Broth":
            if all { return say(("The signs are down to half, and do you know, people have started looking at their soup.", .happy)) }
            if city { out += say(("That old lantern of yours. I had walked past it for thirty years. I thought it was a water tower.", .calm)) }
            if p.has(.power) { out += say(("Regulars sit there now, where they can see the steam. You eat for nothing. No arguing.", .happy)) }
        case "Ines Parcel":
            if all { return say(("I did thirty-nine drops last night, and one sit-down. Button picked the roof.", .happy)) }
            if city { out += say(("Used to be I could do the east side by the glow of the signs. Now I can see where the pavement is. Revolutionary.", .cheeky)) }
            if p.has(.courier) { out += say(("Button has a route of its own now. It visits an old man on the ninth floor. There is never a parcel.", .calm)) }
        case "Aunt Static":
            if all { return say(("You are listening to nothing in particular. The time is morning. The real one.", .happy)) }
            if p.beatenGuardians.contains(.grotto) { out += say(("Maren came up here last night and sang the fifth bar. I did not tape it. Some things you just have to be there for.", .sad)) }
            if p.has(.caps) { out += say(("Four hundred listeners. I know, because they all left their windows open.", .proud)) }
        case "Mica":
            if all { return say(("I made a lamp. From scratch! It's small and it only does one thing. I'm going to put it in my window for Thursdays.", .proud)) }
            if p.has(.star) { out += say(("I've counted a hundred and six. I lost my place twice. I didn't even mind.", .happy)) }
            if city { out += say(("Your lantern flickers. The signs don't. I like it better when it flickers. It's like it's breathing.", .calm)) }
        case "Vero Umber":
            if all { return say(("They have asked me to paint a sign for the lantern. I said: it does not need one. Then I went home and cried like a tap.", .happy)) }
            if p.has(.daylight) { out += say(("So he was a lamplighter! He comes by on Wednesdays now. I am teaching him the letter R. His is a disgrace.", .cheeky)) }
        case "Kit Sparrow":
            if all { return say(("I climbed the big mast last night, all the way up past the lights. There is a lot of up. Nobody ever told me.", .happy)) }
            if city { out += say(("They want me to take down the loudspeakers. I said I would do it for nothing. I would have done it with my teeth.", .proud)) }
        case "Gladwyn Fairweather":
            if all { return say(("Wednesdays, please. If they are still going. I will not sell them this time.", .proud)) }
            if p.has(.daylight) { out += say(("I have changed the label. It says: JAR. Sales are down. I am sleeping very well.", .calm)) }
        // Galehitch
        case "Tansy Thistledown":
            if all { return say(("I have letters again! One for you. It says: Dear Daka, thank you. They ALL say that. My bag is very light and very heavy.", .happy)) }
            if peak { out += say(("The whole harbour is singing! The road to the Skyhearth is open, if your knees are.", .happy)) }
        case "Captain Marrow":
            if all { return say(("I have eight old lamplighters below deck, arguing about who gets the window. Best cargo I ever carried.", .happy)) }
            if p.has(.ship) { out += say(("She floats a hand higher than she used to. Showing off. I have not mentioned it to her.", .proud)) }
            if peak { out += say(("I can see your three lanterns from the crow's nest. You can steer by three. I had almost forgotten how.", .calm)) }
        case "Pell the Baker":
            if p.has(.buns) { out += say(("I have tied the next batch down. They are sulking.", .cheeky)) }
            if peak { out += say(("Lantern, warm air, fair wind, bread! Take a loaf. Take two!", .happy)) }
        case "Granny Oatley":
            if all { return say((p.choice(.chair) == 1 ? "Hush came in after the soup, as quiet as anything. I pretended to be very busy with a spoon." : p.choice(.chair) == 0 ? "Head of the table, and not one of us could stop smiling at that poor bell." : "Somebody put out one more chair. I say nothing.", .happy)) }
            if p.choice(.chair) != nil { out += say(("I counted them again last night. It comes out right now. Funny, how that lets you sleep.", .calm)) }
            else if city { out += say(("We always held the feast right here, at the Long Table. I counted the chairs last night, and do you know, we were always one short.", .worried)) }
        case "Hesper Loom":
            if all { return say(("I have sewn it a new tail. Forty bows. It came down and stood still for the fitting, good as gold.", .happy)) }
            if p.beatenGuardians.contains(.cliffs) { out += say(("I hold its string on Sundays. It pulls a bit. So would you.", .calm)) }
        case "Corin Latch":
            if all { return say(("I tied a knot with nothing in it. Just for the knot. Captain says it's the best one yet.", .proud)) }
            if p.has(.knots) { out += say(("The little one still follows me about. It blows my hat off. I think it's a joke.", .happy)) }
        case "Old Bramwick":
            if all { return say(("Put me down for Mondays, Daka. And Tuesdays. If you will have me back.", .proud)) }
            if p.has(.chime) { out += say(("I stopped because I thought nobody would notice. Nobody did. That is a dreadful thing to be right about.", .sad)) }
            if peak { out += say(("She is lit! Go on up, lamplighter. Whatever took that light must be very cold to have wanted it so.", .calm)) }
        default: return nil
        }
        return out.isEmpty ? nil : out
    }

    /// What they say before anything has changed.
    static func manner(_ name: String) -> [Dialogue] {
        func say(_ lines: (String, SpeakerMood)...) -> [Dialogue] { lines.map { Dialogue(name, $0.0, $0.1) } }
        return switch name {
        case "Granny Burr": say(("Oh, Daka, you are awake. Not a lamp lit in the whole village but yours.", .worried), ("The Great Lantern stands on the tall hill, past the orchard. You cannot miss it. It is the one that is not glowing.", .calm))
        case "Pip": say(("Wanna swing a stick? You do it too! Press Lantern Key, then again, then again. Whoosh!", .cheeky), ("Hold the Lantern Key to wind up a big spin. Gloams hate getting dizzy.", .cheeky))
        case "Old Tamsin": say(("The bridge is sound. I built it. The Gloams on the other side are not my doing.", .calm), ("There is a chest on the high terrace, with my ember pouch in it. Take it, dear. It is only making me sneeze.", .calm))
        case "Miller Oat": say(("Not a breath of wind for days, and still she turns. Good old mill.", .calm), ("See the leaf drifting out at the back? It goes all the way to the hill.", .calm))
        case "Hazel Thorne": say(("Never cut a hedge you have not looked at for a day first. It tells you where it is sore.", .calm))
        case "Orrin Clay": say(("Kiln's cold. The charm shot up the chimney the moment the lantern went. Pop. Like a cork.", .worried), ("I make cups. People say: Orrin, how many cups does a village need? One more. It is always one more.", .calm))
        case "Linnet Reed": say(("I know four tunes. Three are about leaving, and one is about being home for supper.", .cheeky))
        case "Dob Nettle": say(("Walk softly. Wren is nearly asleep. Wren has been nearly asleep for nine nights.", .worried), ("She only drops off when there is a light at the window. Clever girl. Terrible girl.", .calm))
        case "Odalie Broth": say(("Forty years at this corner, and not one night of dark in it. You would think a person would sleep less. You would be right.", .calm))
        case "Ines Parcel": say(("Cannot stop. Well, I can stop. I choose not to look into it.", .cheeky))
        case "Aunt Static": say(("You are listening to nothing in particular. Please continue.", .cheeky))
        case "Mica": say(("Everything in this city is on. All the time. Doesn't it get tired?", .worried))
        case "Vero Umber": say(("I did the last hand-painted sign in Neverdusk. It says OPEN. The shop is shut.", .cheeky), ("A sign used to tell you where a thing was. Now it only tells you it is louder than the next one.", .sad))
        case "Kit Sparrow": say(("I walk the cables. You get the city's whole hum in your feet. Tonight it is all one note, and it is a sad one.", .worried), ("Your bellows are down at the cooling works. Wheezing. I can hear them from up here.", .calm), ("We used to have a lantern, my gran said. Nobody put it out. They just stopped going up.", .sad))
        case "Gladwyn Fairweather": say(("Daylight! Genuine daylight! Only slightly used! ...Good evening. I missed your Lantern Key. Is that a real one?", .afraid))
        case "Tansy Thistledown": say(("Oh! A lamplighter! We had almost given up on you.", .happy), ("Hold Dash in the air, and you glide down like thistle. I should know.", .calm))
        case "Captain Marrow": say(("A ship on the ground is only a building with ideas.", .sad))
        case "Pell the Baker": say(("No lantern, no warm air. No warm air, no fair wind. No fair wind, and nobody docks, and who is going to eat all this?", .worried))
        case "Granny Oatley": say(("Sit, sit. Everybody who ties up here eats at the Long Table. That is the harbour's only rule.", .happy), ("That rockfall blocks the quarry road. It is cracked right through, poor thing. A good pop would do it.", .calm))
        case "Hesper Loom": say(("Every sail in this harbour is mine. The patches are where the stories are.", .proud))
        case "Corin Latch": say(("I can do a bowline, and a sheet bend, and one that hasn't got a name because I invented it by accident.", .proud))
        case "Old Bramwick": say(("Sixty years I have greased this chime, and never a night as thick as this.", .calm))
        default: []
        }
    }
}
