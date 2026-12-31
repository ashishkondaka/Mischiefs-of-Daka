# App screens

Everything here takes plain values and closures. `ScreenDeck` queues the large screens and steers them by touch, pad and keyboard, `DeckView` draws the one that is up,
`DeckOverlay` draws the quiet parts over the running game, and `DeckSupply` is what the session hands them.

- `GameSession.supply` builds the `DeckSupply`: wardrobe, progress, journal, best times of the rides, and what buying, answering and dressing do.
- `GameSession.advance` calls `deck.skim` before `World.step` (tap or hold in a scene) and `deck.watch` after it (cards for whatever was found, questions that are open).
- While a panel is up the game stands still, `handle(_:)` passes every command to the deck, and `closed` clears the held buttons.
- The clothes are kept in `Closet` under their own key, so a new game keeps them.

To add a panel: a case in `ScreenDeck.Panel`, a cursor with `handle` in `ScreenLogic.swift` and a test for it, a view, and one line each in `DeckView` and `ScreenDeck.handle`.

## What is here

| Part | View | Steered by |
|---|---|---|
| Wardrobe: hat, hair, face, clothes, scarf, lantern; locks with hints, new-item dots, start over | `WardrobeScreen` | `WardrobeCursor` |
| Picture book, one painting for every `StoryArt` | `StoryScreen`, `StoryPainting` | `StoryCursor` |
| Bars, subtitles, tap for the next line, hold to skip | `CutsceneOverlay` | `HoldToSkip` |
| A question with answers and "Let me think about it" | `ChoiceCard` | `ChoiceCursor` |
| Journal: road, errands, memory pages, rides | `JournalScreen` | `JournalCursor` |
| Tuppence's shop | `ShopScreen` | `ShopCursor` |
| Something found: item, ride or page | `FoundCard` | any button |
| A world alight, and the next one | `WorldCompleteCard`, `WorldPainting` | any button |
| Nib's bubble; what a guardian's defence still asks for | `CompanionBubble`, `BossHint` | |

`EmblemView` draws every small picture (items, clothes, rides, seeds) and can be used elsewhere. The guide card stays the only tracker; `BossHint` stands in its place only while
a guardian fight hides it.

To look at a screen: `Tumblewick -uishot out.png 852 393 shop`, with `wardrobe story ending scene choice road errands pages rides shop found ride world bubble needs` and the
options `pad`, `keys`, `bigtype`, `page=2`.
