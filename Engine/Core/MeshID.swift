/// Every dynamic or instanced mesh. Built by MeshLibrary. Pivot + size conventions matter: rigs are posed by other files.
/// "faces -Z" means the front of the thing points to -Z. Sizes are approximate, in metres.
nonisolated enum MeshID: Int, CaseIterable {
    // Hero "Daka" (total ~1.3 m incl. hood). Little lamplighter: oversized acorn-cap hood, round face, teal poncho, glowing scarf tail.
    // The tale (built in QuestMeshes)
    case emberMoth       // Nib, the companion: smoky little moth with a coal in his chest, 0.4 tall; pivot = centre; faces -Z; wings NOT included
    case emberMothWing   // right wing; pivot = root; extends +X 0.34 (mirror with scale -1 for left)
    case hush            // the dawn keeper as they truly are: a small old bell with a patched shawl and sleepy eyes, 1.35 tall; pivot = ground; faces -Z
    case feastChair      // carved chair with a cushion, 1.15 tall, seat at 0.5; pivot = ground; faces -Z
    case feastTable      // laid trestle table, 4.2 along X, 0.8 tall; pivot = ground
    case memoryPage      // curled sheet with ink lines and a wax seal, 0.5 tall; pivot = centre; faces -Z
    case bun             // round glazed bun, 0.5 wide; pivot = centre
    case chimeFrame      // 2.4 m post with a crossbeam along X; pivot = ground; tongues hang at x -0.45, 0, +0.45, y 1.95
    case chimeTongue     // brass tube, hangs 0.7 down from the pivot
    case tinker          // Tuppence: acorn-folk with goggles, a leather apron and a clattering backpack, 1.25 tall; pivot = ground; faces -Z
    case gardenShears, sunLens, emberCharm, tuningFork, stormVane   // key items, 0.6...0.8; pivot = centre; face -Z
    case thistlePuff     // drifting thistledown, 0.5; pivot = centre

    case heroBody        // poncho torso; pivot = hip centre; extends y -0.10...+0.45; faces -Z
    case heroHead        // head + face + acorn hood with curled stem; pivot = neck; extends y 0...0.62; radius ~0.33; faces -Z
    case heroArm         // sleeve + mitten; pivot = shoulder; hangs down to y -0.36
    case heroLeg         // legging + big boot; pivot = hip joint; hangs to y -0.38 (sole)
    case heroScarf       // one scarf-tail segment, glowing amber; pivot = front end; extends to z +0.20, width 0.16
    case bellows         // small hand bellows, nozzle to -Z; pivot = handle; 0.5 long
    // Enemies (original "Gloams": ink-shadow creatures wearing found objects)
    case gloambBody      // puddle-blob walker, 0.9 wide 0.75 tall; pivot = ground centre; two glowing eyes face -Z
    case gloambFoot      // pivot = ankle top; 0.22
    case thornbackBody   // armoured beetle-hedgehog that charges, 1.3 long 0.9 tall; pivot = ground centre; faces -Z
    case thornbackLeg    // pivot = hip; hangs to y -0.3
    case wispmothBody    // floating moth-lantern that shoots; 0.7 tall; pivot = centre; faces -Z
    case wispmothWing    // right wing; pivot = root; extends +X 0.8 (mirror with scale -1 for left)
    case bossBody        // "The Snuffer": giant candle-snuffer-bell creature, 4.5 tall 3.4 wide; pivot = ground centre; faces -Z, weak-spot core NOT included
    case bossHand        // floating mitten hand, 1.5; pivot = centre; palm faces -Y, fingers to -Z
    case bossCore        // glowing weak spot orb r 0.7; pivot = centre
    // Pickups / projectiles
    case glimmer         // small faceted light-drop, 0.35 tall; pivot = centre
    case bigGlimmer      // star-faceted, 0.8; pivot = centre
    case petal           // health petal, 0.45; pivot = centre
    case emberShot, burstSeed, gloamShot   // ~0.3...0.45; pivot = centre
    // World objects
    case platformWood    // 3 x 0.4 x 3 lashed planks; pivot = TOP centre
    case platformStone   // 3 x 0.6 x 3 carved floating slab; pivot = TOP centre
    case platformLeaf    // round lily leaf r 1.6, 0.25 thick; pivot = TOP centre
    case springcap       // bouncy mushroom, cap r 1.1, top at y 0.9; pivot = ground
    case greatLantern    // 5 m ornate lantern on a stone plinth r 1.3; pivot = ground; flame NOT included
    case lanternFlame    // 1.2 m teardrop flame, emissive; pivot = base (goes at y 3.1 in greatLantern)
    case checkpointPost  // 1.9 m little lamp post; pivot = ground; lamp at y 1.7 (glow driven by instance)
    case chestBase, chestLid   // 1.1 wide chest; base pivot ground; lid pivot = rear hinge at y 0.55 z +0.35
    case crackedRock     // boulder r 1.3 with glowing cracks; pivot = ground
    case gateDoor        // 4 wide x 4.5 tall x 0.5 round-topped gate; pivot = ground centre
    case pinwheelStand   // 2.2 m post; pivot = ground; hub at y 2.2 z -0.15
    case pinwheelBlades  // r 0.9, spins around Z; pivot = hub
    case brazier         // 1.1 m stone bowl; pivot = ground; fire at y 1.1
    case signpost        // 1.3 m; pivot = ground
    case villager        // friendly acorn-folk, 1.0 m; pivot = ground; faces -Z
    case windmillSails   // r 5 four-sail rotor, spins around Z; pivot = hub
    // Static scenery placed as instanced props (key 0)
    case treeRound, treeTall, treeBlossom   // 5-9 m whimsical trees; pivot = ground
    case bush, fern, flowerA, flowerB, flowerC, tallGrassClump, reed
    case rockSmall, rockLarge, rockArch     // 0.6 m, 2.5 m, 6 m wide x 5 m tall arch (opening 4 wide x 3.6 high along Z)
    case mushroomGlowSmall, mushroomGlowTall, mushroomGiant   // 0.5 m, 2 m, 9 m
    case crystalCluster, fenceSection, lanternString, cottage, windmillTower, ruinPillar, ruinWall, cloudPuff, floatingRock
    // Later Gloams, the gate guardians and what is left of the Snuffer
    case lidlingBody     // shy upright Gloam, 0.7 wide 0.95 tall; pivot = ground centre; faces -Z, lid NOT included
    case lidlingLid      // copper saucepan lid held as a shield, r 0.46; pivot = centre; knob to -Z
    case drizzleBody     // drooping ink-rain Gloam, 1.0 tall; pivot = centre; faces -Z; handle included
    case drizzleParasol  // tattered paper parasol, r 0.75; pivot = hub, ribs hang to y -0.32
    case stovegutBody    // pot-bellied stove Gloam, 1.75 tall 1.5 wide; pivot = ground centre; grate to -Z
    case stovegutFist    // ink fist in an oven mitt, r 0.34; pivot = centre; knuckles to -Z
    case hedgeBody       // meadow guardian: hunched topiary bear, 3.6 tall 3.4 wide; pivot = ground centre; faces -Z; open chest at y 1.5
    case hedgeArm        // leafy arm with bramble claws; pivot = shoulder; hangs to y -1.9
    case hedgeThorns     // armour shell of briars that closes over the chest; same pivot as the body
    case hedgeRoot       // root arching out of the ground with a pulsing vein, 1.5 long along -Z, 0.9 tall; pivot = ground, middle
    case murmurBody      // grotto guardian: hooded mushroom cantor, 2.7 tall 1.7 wide; pivot = ground centre; faces -Z
    case murmurSleeve    // trailing gill sleeve; pivot = shoulder; hangs to y -1.1, right side (mirror for left)
    case blusterBody     // cliffs guardian: storm kite with a patched face, 3.4 tall 2.8 wide; pivot = centre; faces -Z
    case blusterTail     // one ribbon bow of its tail, 0.7 wide; pivot = top; hangs 0.6
    case guardianHeart   // small caged lantern flame, r 0.4; pivot = centre
    case gateSnare       // tangle that holds a gate shut, 4.4 wide 4.4 tall 0.9 deep; pivot = ground centre
    case thornBurst      // cluster of thorns shooting from the ground, r 1, 1.5 tall; pivot = ground
    case inkTide         // lapping puddle of ink, r 1, 0.05 tall; pivot = ground centre
    case crestWave       // one piece of a rolling wave, 1.1 wide along X, 0.7 tall, rolls towards -Z; pivot = ground; white, meant to be tinted
    case guideArrow      // glowing chevron with a dark rim that lies flat, 0.9 wide; pivot = centre; points to -Z
    // The people of the four worlds (built in QuestFolk): 0.95...1.6 m; pivot = ground; face -Z
    case residentBurr, residentPip, residentTamsin, residentOat, residentHazel, residentOrrin, residentLinnet, residentDob, residentOdalie, residentInes, residentStatic, residentMica, residentVero, residentKit, residentGladwyn, residentTansy, residentMarrow, residentPell, residentOatley, residentHesper, residentCorin, residentBramwick
    // Things of the errands (built in QuestErrandMeshes)
    case porchLamp       // 2.1 m bent post with a hanging lamp; pivot = ground; flame NOT included, goes at (0, 1.42, -0.34)
    case lostGlove, twineBall, thimble   // what the jackdaw dropped, about 0.4, larger than life; pivot = ground
    case breakerBox      // street switch box on a post, 1.5 tall; pivot = ground; faces -Z; lever NOT included
    case breakerLever    // red lever; pivot = hinge (goes at (0, 1.12, -0.20) of the box); points to -Z, 0.3 long
    case courierDrone    // "Button": round, one big eye, two rotors, 0.7 wide; pivot = centre; faces -Z
    case daylightJar     // jar with a cork and a proud label, 0.32 tall; pivot = ground; faces -Z
    case neonSign        // 2.6 m wide, 3.4 m tall sign on two legs with a switch below: a bowl, a moth, steam; pivot = ground; faces -Z; only the glass glows
    case loudspeaker     // horn on a pole, 1.9 tall; pivot = ground; mouth to -Z
    case airship         // the Patience: 11 m hull along Z with stub wings and a bowsprit at -Z; pivot = middle of the keel; float bag NOT included
    case liftBag         // patched balloon, 1 m wide, 1.25 tall; pivot = its brass mouth at the bottom
    case liftValve       // brass mouth on a quay post, 0.9 tall; pivot = ground; mouth to -Z, a bag sits at y 0.9
    case windKnot        // bollard with a knotted rope that will not lie still, 1.0 tall; pivot = ground
    case roomLamp        // bedside lamp on a night table with a name plate, 1.15 tall; pivot = ground; faces -Z; flame goes at y 0.86
    case clockWeight     // brass weight of the sky clock with a hook, 0.5 wide 1.1 tall; pivot = hook at the top; hangs down
    // Daka's village: homes face -Z, pivot = ground centre
    case hullHouse, hullHouseTeal          // family home under an upturned hull, 4.6 wide 6 long 3.8 tall
    case longBoat                          // boathouse, 6.8 wide 12.5 long 5.6 tall, open stern, walkable below
    case lampHouse                         // Daka's home: a boat stood on its stern, 6.9 tall
    case podHouse, rootHouse               // giant seed-head; plaited root dome
    case branchLamp                        // 2.9 m bent bough with a hanging lamp
    case fountainLamp                      // dry village fountain, basin r 2.3, 5.6 tall
    case marketStall, cargo                // awning over a counter, 2.6 wide; crates, sacks and a barrel
    case yarnLine, potRack, cradle, reedOrgan   // what tells who lives where
    case hedgePanel, beanTrellis, vegetableRow  // kitchen garden, each 2 m along X
    case tubWheel                          // small mill wheel lying flat, r 0.95; spins around Y; pivot = hub
    // Rides; every size and joint is in `RideShape`. All face -Z, origin on the ground under the middle unless noted.
    case rideBike        // carved frame, saddle, rack; without wheels, crank and bars
    case rideBikeBar     // fork, bars, lamp and bell; pivot = steering head
    case rideWheel       // spoked wooden wheel, radius 0.29; pivot = hub; rolls about X
    case rideCrank       // both cranks and the chain wheel; pivot = its middle; turns about X
    case ridePedal       // pivot = its axle
    case rideBoard       // deck of sign glass and brass with three light coils; pivot = middle of the deck, top at y 0
    case rideVane        // fin at the tail of the board; pivot = hinge, trails to +Z
    case rideSkiff       // hull, outriggers and seat; without wheels, mast and sail
    case rideSkiffWheel  // radius 0.19; pivot = hub
    case rideSailL, rideSailR    // mast with a patched sail that bellies to the left or right; pivot = mast foot, sail trails to +Z
    case rideSled        // runners, slats, hoop and blankets
    case boostStrip      // three glowing chevrons in a brass frame, 3.4 wide, 3 long, lies flat; points to -Z
    case rideStand       // notched post with a small roof and a sign, 1.7 tall, faces -Z; the ride leans beside it at -X
    case stuntRing       // hoop of lamps, radius 1, stands in the XY plane; pivot = centre
    case trialPost       // pole with a pennant, 2.6 tall; pivot = ground; pennant to +X
    // Galehitch, the sky harbour (MeshHarbour.swift)
    case greatShip       // moored freight ship, 26 m long; 8.8 wide; pivot = middle of the envelope, open deck at y -7.19 (3 wide, z -4.8...2), keel at y -9.3; faces -Z
    case skiff           // lugger with a square sail, 5 m long 5 tall; pivot = keel; faces -Z
    case sailLoft        // two-storey workshop under an upturned hull, 5.2 x 4.6, 8.6 tall (pipe 9.9), hoist beam to -Z; pivot = ground floor, posts reach down to y -2 for a pier or slope; door faces -Z
    case chandlery       // shop under an upturned hull, 5.4 x 3.6, 4.4 tall, awning to -Z; pivot = ground; faces -Z
    case harbourCrane    // treadwheel crane, 9 tall, jib reaches 5.5 to -Z; pivot = ground
    case mooringMast     // 13.4 tall with a lamp; pivot = ground
    case dockLamp        // 3 tall, lamp hangs to -Z at y 2.5; pivot = ground
    case cargoPile       // crates, barrels and rope, 2.6 across 1.8 tall; pivot = ground
    case windsock        // 5.6 tall, blows to +X; pivot = ground
    case windSled, cargoPallet, liftCage     // carry the hero: 3 x 3, walkable top at y 0
    // City (Neverdusk): made by CityKit in Art/MeshCity*.swift. Metres, width along X x depth along Z; pivot on the ground unless noted; "front" is where the good side looks.
    case cityHomeA  // one floor of a house, 5.2 x 5.2, 3.2 tall, front -Z; stack at y + 3.2: long window, conditioner
    case cityHomeB  // the same with a bay window, 0.65 out over the street
    case cityHomeC  // the same with a balcony 0.95 deep, laundry and pots
    case cityHomeD  // the same with small windows, risers, tin patches
    case cityShopOpen  // ground floor 5.2 x 5.2, 3.6 tall, open bar with shelves; homes go on top at y 3.6
    case cityShopShut  // the same with a rolled-down shutter and a house door (0.86 x 1.75)
    case cityRoof  // lid of a stack, 5.2 x 5.2: parapet, tank, aerial; flat top at y 0.12
    case cityGarden  // lid of a stack: vegetable beds, bench, bulbs on poles
    case cityBlock  // house for the second row, 10.5 x 9.5, 34 tall, goes 6 below its pivot; do not walk up to it
    case citySpireA  // far tower, 17 wide, 72 tall, 30 below its pivot
    case citySpireB  // far tower like a bulb on a stem, 21 wide, 82 tall
    case citySpireC  // three far towers together, 18 wide, 74 tall
    case citySignTallA  // sign standing out from a wall, 1.5 deep, 5.5 tall, pivot = its middle on the wall; light takes the tint
    case citySignTallB  // the same, other words
    case citySignTallC  // the same, other words
    case citySignWideA  // sign flat on a wall, 4 x 0.95, front -Z, pivot = middle on the wall
    case citySignWideB  // the same, gift
    case citySignWideC  // the same, fish
    case citySignRoundA  // round sign on an arm, 1.3 across, 1.65 out: umbrella
    case citySignRoundB  // the same: jar
    case cityStrip  // 5 m of light tube along X for edges and eaves
    case cityAwning  // 4.4 wide, 1.7 out to -Z, pivot = top edge on the wall (y about 2.9 over a shop)
    case cityCables  // 10 m bundle of cables with bulbs along Z, hangs 1.3
    case cityLaundry  // 7 m washing line along X, hangs 1.4
    case cityLamp  // street lamp, 3.7 tall, reaches 1.1 to -Z; light at (0, 3.3, -0.9)
    case cityStall  // market stall 3.1 x 2.1, 2.7 tall, front -Z
    case cityCrates  // crates and a jar, 1.9 x 1.1, 1.3 tall
    case cityVending  // machine selling light in bottles, 1.0 x 0.8, 2.0 tall, front -Z
    case cityRail  // 2.5 m of railing along X, 1.1 tall
    case cityPlanter  // 2.4 x 0.7 box of plants, rim at 0.55
    case cityParasol  // table and two stools under a parasol, 2.4 across, 2.4 tall
    case cityVent  // roof vent 1.2 x 0.8, 0.34 tall
    case cityMast  // LANDMARK: tower of horns on five legs, 15 across, 47.8 tall; one can walk between the legs
    case cityViaduct  // 12 m of beam along Z for the hanging tram, pivot = running face; 1.0 up, 0.75 down
    case cityPylon  // carries the viaduct, 34.8 down from its pivot
    case cityTram  // car hanging under the viaduct, 2.6 x 9.5, 3.5 down from its pivot
    case cityGondola  // open cabin, floor 3 x 3 with its flat top at y 0, 4.6 to the hanger
    case cityLift  // lifting platform, 3.1 x 3.1, flat top at y 0
    case cityHouseboat  // 3.2 x 8.5, 3.9 tall, waterline at y 0
    case cityEngine  // engine under a platform, 5.8 across, 7.7 down from its pivot
    case cityHorns  // loudspeakers on a post, 5.0 tall
    case citySlat0  // board 1 of 8 of the billboard, 1.9 x 9, pivot = top middle, turns about y, picture on -Z; hang it at CityKit.slatHook(i)
    case citySlat1, citySlat2, citySlat3, citySlat4, citySlat5, citySlat6, citySlat7  // boards 2 to 8
    case cityPitched  // lid of a stack: tin roof, 5.6 x 5.8, ridge along X at 2.4, chimney 3.3
    case cityPod  // round room bolted to a wall, 2.4 x 1.9, 2.3 tall, front -Z, pivot = its foot on the wall
    case cityGateHouse  // house over the street, 9.8 x 4.6, 10.5 tall; way through 6.6 wide, 4.4 high, along Z
    case cityTank  // wooden water tank on legs, 2.4 across, 4.6 tall
    case cityPipes  // risers for a wall, 1.4 wide, 3.2 tall, 0.3 out to -Z, join end to end
    case cityDeck  // floor of the town, 6 x 6, flat top at y 0, 1.3 down
    case cityBridge  // 8 m along Z, 2.4 between the rails, flat top at y 0
    case cityStairs  // 2.4 wide, climbs 1.6 over 2.8 to -Z, pivot = foot of the first step
    case cityFireStair  // iron stair on a wall, climbs one floor (3.2), 4.5 along X, 1.1 out to -Z
    case cityRamp  // 3.1 wide, climbs 1.2 over 3.6 to -Z, pivot = foot
    case cityGlideRail  // 6 m rail for the board along Z, rider's line at CityKit.glideTop (0.95)
    case cityGlideBend  // quarter turn, radius 4: from (0, 0, 0) heading -Z to (4, 0, -4) heading +X
    case cityGlideStart  // way up to the rail, 2.6 m to -Z, ground to 0.95
    case cityGlideCable  // 12 m cable for the board along Z, height under its ends = CityKit.cableTop(z)
    case cityCanalWall  // 6 m along X, pivot = top front edge (coping 0.02 above it, so a deck may run under), 4.5 down, 0.8 thick, water side -Z
    case citySluice  // frame over the canal, 7.2 wide, 7.3 tall, opening 4 x 3.3
    case citySluiceGate  // its gate, 4.1 x 3.3; lifts by CityKit.sluiceLift
    case citySluiceWheel  // its hand wheel, 1.2 across; sits at CityKit.sluiceHub, turns about z
    case cityPole  // cable pole, 7.1 tall, arms 2 along X; cables end at +-CityKit.poleHook
    case cityBench  // 1.8 x 0.7, seat at 0.46, front -Z
    case cityNotice  // board of paper bills, 2.1 wide, 2.1 tall, lit, front -Z
    case cityBins  // drum, sacks, broken fan, 1.7 x 0.9, 0.9 tall
    case cityTramStop  // shelter 6 x 2.6, step at 0.18, 2.9 tall, sign 4.2, open to -Z
    case cityCart  // street cook's hand cart, 2.3 x 1.2, 2.1 tall
    case cityCarrier  // floating pallet 2.8 x 2.0, flat top at y 0, nose to -X
    case cityFish  // fish of light, 3.1 long, head to -Z, pivot = its middle; takes the tint
    case cityGloamTube  // sign tube a Gloam wears, reach 1 around its middle, hook on top; takes the tint
    case cityWalkerA, cityWalkerB, cityWalkerC  // passers-by: umbrella 1.9 tall, hood 1.15, porter 1.55; pivot = ground, face -Z, tint = coat
    case cityBillboard  // frame for the eight boards, 17.3 wide, 13.5 tall, 2.4 free below, front -Z
    case bagFerry        // ferry between two slim gasbags, 6.1 wide 11.8 long, 6.4 tall; pivot = deck top (y 0, flat, 3.4 x 9), headroom 3.2, screw down to y -1.9; faces -Z
    case harbourHouse    // fisher's cottage, 5.4 x 5.9 with the eaves, 5.2 tall (pipe 5.8), porch to -Z; pivot = ground; door faces -Z
    case canvasHouse     // round hut roofed with a gasbag nose, 5.2 across, 4.3 tall (pipe 5.4); pivot = ground; door faces -Z
    case lodgingHouse    // three crooked storeys, 4.3 x 4.8, 8.9 tall (pipe 9.8), outside stair on +X up to y 2.55; pivot = ground; door faces -Z
    case harbourLight    // landmark: rubble base r 3, boarded tower, gallery at y 12.86, lamp at y 14.2, 17.7 tall; pivot = ground; door faces -Z, signal yard and shed to +X
    case pierDeck        // 4 x 6 m along Z, flat top at y 0, piles down to y -6; pivot = middle of the top; pieces join end to end
    case pierNarrow      // 2 x 5 m along Z, flat top at y 0, piles down to y -5; pivot = middle of the top
    case pierHead        // 8 x 8 m end piece, flat top at y 0, corners cut at -Z, mooring posts to y 1, piles down to y -7; joins a pier at +Z
    case pierSteps       // 2.3 wide, rises 2 m from z 0 to z 3.6 (towards +Z); pivot = foot of the steps, ground
    case pierRail        // rope rail, 4 m along X, 1 tall; pivot = ground, middle
    case gangplank       // 1.2 x 5 m along Z, flat top at y 0; pivot = middle of the top
    case ropeBridge      // 1.7 x 8 m along Z, level planks at y 0, hand ropes to y 1.3; pivot = middle of the top; pieces join end to end
    case harbourWinch    // 2.1 x 1.2, 1.6 tall, rope runs to -Z; pivot = ground
    case harbourCrate    // 1.2 x 1.2, flat top at y 1.0; pivot = ground
    case harbourBarrel, ropeCoil   // 0.8 across 0.96 tall; 1.1 across 0.5 tall; pivot = ground
    case sailRolls       // rolled sails on a trestle, 1.5 x 2.6 along Z, 1.35 tall; pivot = ground
    case netRack         // nets over a rail, 4.1 along X, 1.6 deep, 2.15 tall; pivot = ground
    case wickerPots      // three wicker traps, 1.8 across, 1.25 tall; pivot = ground
    case fogBell         // bell under a small roof, 1.9 wide, 2.9 tall; pivot = ground; faces -Z
    case laneStreamer    // pole with three streamers that blow to +X, 4.5 tall, 3.1 long; pivot = ground; marks a wind lane
    case laneKite        // box kite with a tail, 1.5 + 3.2 long towards +X, 0.9 tall; pivot = middle of the kite; hangs in the air beside a lane
    case regattaBuoy     // striped float bag with a pennant (to +X) above and a lamp and sinker below, 1.6 across, y -3.0...2.6; pivot = middle of the bag, in the air
    case regattaGate     // two masts on float bags with bunting, opening 7 wide 4 high along Z, y -0.8...6.4; pivot = air, middle, level with the bags
    case ternStanding    // storm bird, 0.55 tall; pivot = feet; faces -Z
    case ternGliding     // the same bird in the air, 1.45 span; pivot = centre; flies to -Z
    case ternPosts       // two lashed mooring posts with a bird on each, 2.1 tall; pivot = ground
    // The stranded freighter: set bow at z -6, middle at 0, stern at z +6 for a whole ship, or pull the pieces apart. Hold floor y 0.06, upper deck y 2.7, both flat; keel 1.1 below ground
    case wreckBow        // 6.4 wide 8.5 long (sprit to z -5.2), rail at y 4 to 5.4; open to +Z, two holes in the planking; pivot = ground
    case wreckMiddle     // 6.6 wide 6.5 long, open at both ends, breach 2.2 wide at +X, hole in the deck with a crate below as a step; pivot = ground
    case wreckStern      // 6.4 wide 7.2 long, open to -Z, cabin on deck with a flat roof at y 4.76, rudder at +Z; pivot = ground
    case wreckRibs       // bare frames and keel to run through along Z, 6.7 wide 7.5 long 3.7 tall; pivot = ground
    case wreckCanopy     // hoops of the envelope with torn cloth, vault along Z, 8.6 wide 7.5 long 4.3 tall; pivot = ground
    case wreckRaft       // torn piece of deck on two float bags, 3.3 x 3.4 flat top at y 0; pivot = middle of the top
    case wreckMast       // fallen mast with yard and sail, 9.2 along X, 5 deep, 0.95 tall; pivot = ground
    case wreckScrew      // half-sunk air screw, 3.8 across 3 tall; pivot = ground; faces -Z
    // Rock of the storm coast
    case galeCliff       // 10.5 wide 5.5 deep, flat top at y 8, base at y -1.4; front to -Z, closed all round; pivot = ground
    case galeStack       // rock stack 6.5 across, flat top about 4 m across at y 12, base at y -1.4; pivot = ground
    case galeLedge       // ledge to stand on, 5 x 4, flat top at y 0, 2.8 deep; pivot = middle of the top; its back (+Z) goes into a cliff
    case galeArch        // rock arch 9 wide 3.4 deep 6.8 tall, opening 4 wide 4.3 high along Z; pivot = ground
    case galeRock        // boulder 2.5 across 1.35 tall; pivot = ground
    // The frozen observatory (MeshObservatory*.swift). `Observatory.solid(id)` is the collider of a part, `Observatory.flame(id)` the place of its flame
    case orreryRing       // decorative ring, radius 10, 0.5 thick, flat; stand it up or hang it; pivot = centre
    case orrerySun        // caged lamp of old amber glass, radius 2, out; pivot = centre; drawn as a RenderInstance with `glow` only its glass burns
    case orreryColumn     // stone foot, gears and bronze shaft, 11 tall, foot radius 3.3; collars for arms at y 3.8 and 7.8; pivot = ground
    case orreryArm        // arm of a planet: collar round the column, reaches 9 to -Z, cup at the end; pivot = middle of the collar
    case worldBanded      // banded planet, radius 1 with a ring of 1.75; stands on its socket 1.76 below the pivot; pivot = centre
    case worldMoon        // pocked stone moon, radius 1, socket 1.7 below; pivot = centre
    case worldIce         // planet of split blue ice, radius 1, socket 1.7 below; pivot = centre
    case ringRoad         // one eighth of a ring road: 4.4 wide, radius 24, deck at y 0, girders to y -1.16; pivot = CENTRE OF THE RING, piece lies to -Z; turn by 45 degrees for the next
    case ringRoadBroken   // the same piece torn off a little past its middle; the stump starts at the -22.5 degree end (+X side)
    case ringPier         // pier with a bronze yoke, 9.3 tall, 3.4 square; holds a ring road whose deck is at y 9, road along Z; pivot = ground
    case clockBridge      // girder bridge, 12 along Z, 3.2 wide; pivot = middle of the deck, deck at y 0
    case gearSmall        // gear, radius 1.2, 0.30 thick; lies flat, top at y 0; pivot = top centre
    case gearLarge        // gear, radius 3, 0.42 thick, plated between the spokes so that one can stand on it; top at y 0; pivot = top centre
    case clockTrain       // upright gears in an iron frame with chains and weights, 7.4 along X, 7.6 tall, 1.6 deep; pivot = ground; faces -Z
    case brokenDome       // broken dome, radius 14, 17.4 to the star; stands on the walls (put it at y 5); slit to -Z, wound to +X; pivot = middle of its springing line
    case fallenShutter    // fallen leaf of the dome shutter, 2.7 wide, 8 along Z, hump 1.15 high; pivot = ground
    case hallWall         // 30 degree bay of the round hall, radius 14, 5 tall, round window; pivot = MIDDLE OF THE HALL on the floor, bay lies to -Z; twelve bays close the ring
    case hallGate         // bay with an open gate, 3.6 wide 4.1 tall; same pivot as hallWall
    case skyGlass         // the great telescope, 17.4 long, radius 1.7; pivot = trunnion; looks along -Z
    case skyGlassMount    // stone drum, turntable and fork, 7.8 tall, radius 3.5; trunnion at y 7; pivot = ground
    case spyglass         // brass spyglass on a tripod, 1.5 tall; pivot = ground; looks to -Z
    case starFloor        // round star map, radius 6, flat top at y 0, 0.35 thick; pivot = top centre
    case starFloorArc     // 30 degree slab from radius 6 to 10; same pivot as starFloor, lies to -Z
    case starTile         // 4 x 4 floor piece with a compass star, flat top at y 0; pivot = top centre
    case frostStairs      // eight steps, 4 wide (4.7 with cheeks), 2.4 up over 5.4 towards -Z, bottom edge at z +2.7; pivot = ground
    case frostPillar      // fluted pillar, 6 tall, 1.6 square; pivot = ground
    case frostPillarBroken   // its stump with two fallen pieces, 2.6 tall; pivot = ground
    case starRail         // bronze railing, 3 along X, 1.1 tall; pivot = ground
    case roomBramwick, roomGladwyn, roomLongEdda, roomLittleEdda, roomTobit, roomPlum, roomRook, roomMarnie, roomDaka   // guest rooms: stone cells 4.4 wide 3.4 deep 3.9 tall, open to -Z, door leaf 1.7 tall stands out to z -2.6 on the left; floor at y 0; pivot = floor
    case lampBramwick, lampGladwyn, lampLongEdda, lampLittleEdda, lampTobit, lampPlum, lampRook, lampMarnie, lampDaka   // their lamps, 0.38...1.45 tall, out; pivot = foot; stand them at Observatory.bedside, flame place in Observatory.flame
    case icePipe          // half-pipe, 8 along Z, 6.5 between the lips, 10.6 across the foot, 2.75 deep, bottom at y 0.22; pivot = ground
    case icePipeTurn      // the pipe turning 45 degrees left at radius 12; pivot = middle of its entry at z 0, heading -Z; mirror with scale x -1 for right
    case iceBank          // banked bend of 45 degrees left at radius 14, 6.5 wide, 2.6 high outside with a fence; pivot = middle of its entry
    case iceKicker        // kicker, 4 wide, 5 along Z, takes off at y 1.5 towards -Z; pivot = ground
    case iceSpires        // splinters of ice, 3 across 4 tall; pivot = ground
    case icicleRow        // icicles on a lip of snow, 3 along X, hang to y -1.6; pivot = top
    case frostFlower      // one flower of rime, 0.45 tall; pivot = ground
    case frostPatch       // patch of frost flowers, 1.6 across 0.5 tall; pivot = ground
    case snowDrift        // drift, 3.2 along X 2.2 deep 0.6 high; pivot = ground
    case snowBank         // wind-cut drift, 6 along X, 1.2 high, crest curls to -Z; pivot = ground
    case frostLamp        // way lamp of the sled runs, 2.8 tall, hangs to -Z; pivot = ground; flame place in Observatory.flame
    case sledShed         // open timber shed, 5.2 x 4, ridge at 4.1, open to -Z; the middle of the floor is free; pivot = ground
    case treeElder        // giant of the old wood: 17 tall, crown 15 across and clear of the ground by 7; trunk r 1.1, roots reach 3.4; pivot = ground
    case pierTrestle      // four raking legs with crosses under a pier, 3.2 square at the top, 48 deep; pivot = top; its foot is meant to stand in cloud
}
