# Building rides, and judging a build

Limits the game checks, and the picture settings that matter on a phone.

## Roads

`RideRules` in `Engine/World/RideKit.swift` is what `LevelValidator` enforces. A road is a `RideRoad`: the centre line, a width, and a surface. `RideRoad.along` smooths the points, spaces them, and banks the bends. Its default width is 5.5 m.

- Width at least 4.5 m.
- Bends of at least 13 m radius, and slope of at most 0.30 rise per metre. The validator ignores the two points at each end when it measures bend and slope.
- Along the line, the ground has to sit within 0.5 m. At the middle, and at 0.42 of the width to either side, nothing solid may occupy the body of a rider (a sphere of radius 0.55 m, centred 1.1 m up).
- A leap on the level may be at most 7 m on the bike, 10 m on the hoverboard, 13 m on the skiff and 6.5 m on the sled. Each metre of rise costs 3 m of that gap. Each metre of drop adds 0.5 m, down to 8 m of drop. A landing more than 0.9 m higher is refused.
- A `.drive` node follows a ride road. Without the ride, that stretch is on foot, and it may cross a gap that is a jump.
- A free road is a causeway. The builder's note asks that both ends reach 3 to 5 m into the ground they join, at that ground's height.
- Nodes marked `.drive` stay at most 14 m apart. `drive(road)` places them about every 9 m.

One ride per world, and exactly one stand of that kind with `gift: true`. The route has to pass within 2.9 m horizontally and 1.7 m vertically of that stand. The constant behind the horizontal test is `RideRules.giftReach` (3.2), and the validator subtracts 0.3. Other stands of the same kind are for show and for hopping on.

Stunt goals use ids `region * 1000 + 950...979`. Trials use `region * 1000 + 980...989`. Rewards are paid once.

```swift
let road = RideRoad.along([a, b, c, d], width: 5.6, surface: .earth)
kit.causeway(road)                 // free in the air. style: .boards for planks and ropes
kit.trails.append(road.trail)      // or on an isle: before the isle
kit.open(road)                     // after it. causeway already does this
author.drive(road)
```

`ramp`, `leap`, `rail`, `rideWater`, `windLane`, `ice`, `snow`, `boostStrip`, `stuntRing`, `stuntLanding`, `trial`, `rideStand` and `noRide` are on the same kit. Points are in the coordinates of that level file. `Anchor.sheet` moves a finished world into place.

`build/harness ride` runs the ride checks. `build/harness check` runs the validator.

## On a phone

Settings, Picture:

- Performance readout puts frame rate, the slowest frame, CPU time, GPU time, the upscaler, resolution, draws, triangles, memory and heat over the game.
- Performance log writes one line a second to `performance.csv` in the app's Documents folder. The previous session is kept as `performance-before.csv`. Nothing is sent anywhere. On a Mac the folder is `~/Library/Logs/Mischiefs of Daka`. From a phone: Xcode, Window, Devices and Simulators, select the game, and download the container.
- Extra frames is off unless asked for, and the row is shown only where the device can do it. MetalFX then draws one picture between every two. It stays off when the device is hot, short of memory, in Low Power Mode, or the screen is below 120 Hz.

An installable build is a Release archive (Product, Archive). The project treats warnings as errors and includes `App/PrivacyInfo.xcprivacy`.
