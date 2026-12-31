import CoreText
import ImageIO
import Metal
import SwiftUI
import simd

// The pictures for the store page and the README: the real world from the real renderer, through the game's own camera, with the real HUD from App/ on top.
// `pictures <views.txt> <folder> [w h scale] [name ...]` paints the views of the file; `pictures places` lists roads, foes and checkpoints to choose from.
// A name stands for every view that begins with it. See Tools/Pictures/views.txt for what a line may say.
let args = CommandLine.arguments
Pieces.waits = true                                          // full detail before the picture is taken
if args.dropFirst().first == "places" { Studio.places() } else if args.count > 2 {
    let n = args.dropFirst(3).compactMap(Double.init), names = args.dropFirst(3).filter { Double($0) == nil }
    let ok = try Studio(size: n.count > 1 ? CGSize(width: n[0], height: n[1]) : CGSize(width: 956, height: 440), scale: n.count > 2 ? n[2] : 3).run(args[1], to: args[2], only: names)
    exit(ok ? 0 : 1)
} else { print("usage: pictures <views.txt> <folder> [w h scale] [name ...] | pictures places"); exit(1) }
