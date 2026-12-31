# Mischiefs of Daka

Mischiefs of Daka is a 3D action game for iPhone. Daka is the lamplighter of the Lantern Isles, high above the clouds. Four Great Lanterns have gone out, and the Gloams, shadows with no light to belong to, are loose. Daka sets out with the Lantern Key to light the lanterns.

On the phone the app is called MoD. The Xcode project is named Tumblewick, which is also the name of the first world.

<p>
<img src="docs/pictures/lantern-key.jpg" width="49%" alt="Daka, a red-haired boy in a teal jacket, holds up the Lantern Key in front of his boat-shaped cottage in Tumblewick.">
<img src="docs/pictures/wind-skiff.jpg" width="49%" alt="Daka sails the wind skiff along the harbour of Galehitch at golden hour, past a moored airship and painted houses.">
<img src="docs/pictures/observatory.jpg" width="49%" alt="Daka and Nib in the frozen observatory by day, under the great telescope, as a foe with a copper shield comes closer.">
<img src="docs/pictures/snuffer.jpg" width="49%" alt="Daka runs at the Snuffer, a huge grinning bell with purple hands, under the northern lights.">
</p>

## The four worlds

The worlds are one place. Their names and the lines under them are the ones the game shows.

| World | Line under the name | What is there |
| --- | --- | --- |
| Tumblewick | A village in the crook of the wood | A lamp-makers' village in a hollow, and a wooden bike |
| Neverdusk | Bright everywhere, warm nowhere | Districts on platforms, at night, in the rain, and a hoverboard |
| Galehitch | Where the sky is tied up for the night | A sky harbour of cliffs, piers and wind lanes, and a wind skiff |
| The Skyhearth | One minute to dawn, for nine years | A frozen observatory, sled runs of snow and ice, and a frost sled |

Each of the first three worlds ends at a gate and its guardian. The Skyhearth ends with The Snuffer.

## What Daka can do

Daka starts bare-headed, with copper hair, a teal trail jacket, brown trousers, laced boots and a long amber scarf. The acorn cap is in the wardrobe.

The Lantern Key is a big key of dark wood and brass, as tall as Daka. A small flame burns in a cage in its shaft, the grip end is shaped like a leaf, and its three teeth are a wave, a leaf and a little house with a lit window. Daka swings it. Stand close to a great lantern and the button says Light. When the Lantern Key button lights and says Counter, Strike back or Flare, that is what the next press will do.

Daka can walk and run. After a moment of steady running, Daka breaks into a sprint, with no extra button. Daka can jump, and jump again in the air. Tap Dash to dash. Hold Dash for about a third of a second on the ground to ride, if you own one and there is room, or else to sprint where riding is not possible. Hold it in the air to glide, once you have the Gust Bellows. Three tools turn up along the way: Ember Toss, the Gust Bellows, and Burst Seed.

Each world has one ride, given at a stand and kept after that: the Wooden Bike, the Hoverboard, the Wind Skiff and the Frost Sled. The hoverboard floats, including over water. Call a ride where there is room, and hop off the same way. While riding, the dash button is a boost and the jump button is a hop. On the hoverboard the jump is held, then let go. Another hop in the air is a trick. The wind skiff does that trick only while it is boosting. A swing of the Lantern Key clears small Gloams. The tool button rings the bell.

A guide, on by default, names the next thing to do and the way there. Settings can turn it off. The time of day can be stepped, or left to run. Glimmers are the coins, spent at the tinker. Clothes live in the wardrobe, apart from the journey, so starting again keeps what was earned.

The game saves as the journey moves on, at checkpoints and when you pause or leave. A save from an older version still loads. Anything missing or unreadable falls back on its own.

When the phone runs hot, the game lowers its frame rate, its resolution and its grass until the phone cools. Low Power Mode caps the frame rate. A memory warning lowers the resolution and stays until the next launch. Heat, Low Power Mode and a memory warning all turn ray tracing off.

## Controls

Touch controls hide when a controller or a keyboard is in use, and come back when you touch the screen. Their size, opacity and side (left-handed) are in Settings. So is a calm camera with no shake or zoom kicks. The system's Reduce Motion switch does the same. The camera can follow from further back or from closer in. Automatic comes close in the city. Close and Classic each hold one distance. Menus work from a controller or a keyboard.

| Action | Touch | Controller | Keyboard and mouse |
| --- | --- | --- | --- |
| Move | D-pad: the centre walks, the edge runs | Left stick or D-pad | W A S D or arrows |
| Sprint | A steady run, with no extra button | Same | Same |
| Camera | Drag on empty ground | Right stick | Drag |
| Recentre the camera | Eye button | LT | R |
| Time of day (tap for the next, hold to let it run) | Sun and moon button | Press the right stick, or hold | T, or hold |
| Jump, and again in the air | Leaf, the bottom button | A | Space |
| Lantern Key | Lantern Key | X | J, or click |
| Dash | Wind, a tap | B, a tap | K or Shift, a tap |
| Hold Dash | Hold the wind button for about a third of a second: ride if there is room, else sprint | Hold B for about a third of a second: ride if there is room, else sprint | Hold K or Shift for about a third of a second: ride if room, else sprint |
| Glide | Hold Dash in the air, with the Gust Bellows | Hold B in the air, with the Gust Bellows | Hold K or Shift in the air, with the Gust Bellows |
| Use a tool. Hold the Gust Bellows to blow | Tool, the top button | Y or RT | L |
| Swap tool | Arrows | LB | Tab. Q for the previous |
| Call the ride, or hop off | Ride, under the Lantern Key, shown where a ride can be called or left | View. L3 calls the ride | F |
| While riding: hop, and a trick in the air | Leaf. On the hoverboard, hold it, then let go | A. On the hoverboard, hold it, then let go | Space. On the hoverboard, hold it, then let go |
| While riding: boost, Lantern Key, bell | Wind, Lantern Key, Tool | B, X, Y | K, J, L |
| Talk, pick something up, close a message | Amber pill | RB | E |
| Pause | The top corner | Menu | Esc or P |

## How it is made

The picture is drawn by the game's own Metal renderer. There is no third-party engine. Meshes, terrain, music and most sounds are made by the code. The music is played by the game's synth. Recorded body movements (Quaternius, Universal Animation Library, CC0) are in `Media/moves.bin`, made by `Tools/moves.py`. The app icon is the same lamp drawn on the menus.

The shaders ship as text and are compiled when the game starts, so Xcode's optional Metal toolchain is not required.

Ray tracing has three settings, under Settings, Picture, and only on a device that can trace rays:

- Off.
- Story scenes, the one the game starts on. The full effect plays in story scenes.
- Everywhere. Reflections and the sun's shadows also play while you are playing. It uses more battery.

Heat, Low Power Mode and tight memory turn ray tracing off.

The four worlds are built together. Starting the game spends a moment making them, behind the loading picture. After that, Daka travels from one world to the next with no loading pause. Detail around Daka comes and goes with distance while the game is playing.

A few pictures and sounds come from elsewhere. They are listed in [CREDITS.md](CREDITS.md). If those files are missing, the game paints its own bark and paving, and plays its own sounds.

## Build and run

The versions are in `project.yml`: Swift 6.0, iOS 17.0, and macOS 14.0 for the Mac window. The signing team is left blank, for you to fill in.

1. Generate the Xcode project:

        xcodegen generate

2. Open `Tumblewick.xcodeproj`.
3. Select the Tumblewick target, open Signing & Capabilities, and enter your own team.
4. Choose your iPhone, on iOS 17 or later, and run.

TumblewickMac is the same game in a Mac window, on macOS 14 or later. A real iPhone is the place to judge the picture. Extra frames need MetalFX and are not offered in the iOS Simulator. Where a MetalFX upscale cannot be made, the renderer uses its own.

## Checks

From the project folder:

    zsh Tools/check-all.sh

That builds the headless harness once, with `Tools/check.sh`, then runs every check. At most six run at the same time. Each writes a log in `build/checks/`. A check that runs longer than six minutes is stopped and counted as failed. A crash, an empty log or a non-zero exit is a failure. The script prints one line per check, then a total, and exits with 1 if anything failed.

    zsh Tools/check-all.sh --list
    zsh Tools/check-all.sh tale guide

`--list` prints the names. Any other arguments run only those checks. A name with a space is one check: quote it, or write the two words. A name that is not in the list fails, and is not handed to the harness. The harness also accepts `motion measure`, which is not part of the list.

| Name | What it does |
| --- | --- |
| `bot` | Walks the route |
| `tale` | Plays the story, the errands and the saves |
| `guide` | Checks that each next step is announced and can be reached |
| `check` | Runs the level validator and lists the checkpoints |
| `harbour` | Tries the wind skiff's glides |
| `ride` | Tests the four rides |
| `skin` | Checks bones, faces and mesh swaps. This one draws, so it needs the graphics chip |
| `day` | Checks the time of day |
| `camera` | Walks a road and measures the follow camera |
| `feel` | Checks the feel of hits and movement |
| `fight kinds` | Fights each kind of foe |
| `fight guardians` | Fights the gate guardians |
| `fight boss` | Fights The Snuffer |
| `pace` | Checks walking, running, sprinting and holding Dash |
| `saves` | Loads old, damaged and odd saved games |
| `gates` | Tries to get past every closed gate too early |
| `steps` | Times the game logic of the whole route, and looks for hitches |
| `motion measure` | Measures the recorded body movements. A harness command of its own, not run by this script |

Limits for people adding rides, and how to judge a build on a phone, are in [docs/BUILDING.md](docs/BUILDING.md).

## Credits

Most of what you see and hear is made by the game. The files that come from elsewhere, and the terms they came under, are in [CREDITS.md](CREDITS.md).

## Rights

This source is published so it can be read. All rights reserved. No licence is granted to copy, change, or reuse it.
