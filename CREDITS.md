# Credits

Most of what you see and hear in Mischiefs of Daka is made by its own code. These files come from others, who gave them away under
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/): no rights reserved, no credit required. Thank you all the same.

| In the game | From | Source page | Licence |
|---|---|---|---|
| Bark of the trees (`Media/photographs.astc`) | ambientCG, Bark 014 | https://ambientcg.com/view?id=Bark014 | CC0 1.0 |
| Paved lanes of the village (`Media/photographs.astc`) | ambientCG, Paving Stones 036 | https://ambientcg.com/view?id=PavingStones036 | CC0 1.0 |
| Steps, landings, blows, breaking rock and wood, glints | Kenney, Impact Sounds 1.0 | https://kenney.nl/assets/impact-sounds | CC0 1.0 |
| Steps, coins, doors, cloth, latches | Kenney, RPG Audio | https://kenney.nl/assets/rpg-audio | CC0 1.0 |
| Menu sounds | Kenney, Interface Sounds 1.0 | https://kenney.nl/assets/interface-sounds | CC0 1.0 |
| Animations: standing, talking, walking, running, landing, reaching out, falling (`Media/moves.bin`) | Animations: Quaternius, Universal Animation Library | https://quaternius.com | CC0 1.0 |

All of them were changed: recoloured, filtered, layered, trimmed, levelled and fitted to Daka's own build. To make the files again from the downloaded packs:

    python3 -I Tools/textures.py "<folder with the packs>"
    python3 -I Tools/sounds.py "<folder with the packs>"
    python3 -I Tools/moves.py "<folder with the packs>"
