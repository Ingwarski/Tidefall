# Tidefall

![Tidefall launch screen, overlooking Fern Strait](Preview/Harbor.jpg)

Ride two 1,500-metre crossings on a prehistoric surfboard. Follow the amber trails and catch currents to reach the far side before you lose speed. Both levels can be finished on the starting board.

## Landing boosts, shortcuts and giant wakes

**Perfect landings.** Line up with the middle of the turquoise arrows. When the gold landing prompt appears, tap or press **Space**. Touch down within 3.5 m of the arrows and 1.25 m of their center line for an extra burst of speed. The burst lasts 1.3 seconds and fades as the spray settles. You can still catch an ordinary current without jumping.

**Choose a channel.** Each region has a fork. Follow turquoise for the safe route or steer between the gold flags, jump the rock and stay inside the buoys through the last gate. The shortcut saves 6 m of travel, keeps your current chain and pays **12 extra amber**. Missing the jump costs speed. Leaving the gold lane early forfeits the bonus.

| Crossing | First gold channel | Second | Third |
| --- | --- | --- | --- |
| The Lost Coast | Left, 116–170 m | Right, 476–530 m | Left, 1,076–1,130 m |
| The Ice Passage | Right, 116–170 m | Left, 596–650 m | Left, 1,076–1,130 m |

![Two paths open up on the Lost Coast](Preview/Fork.jpg)

**Ride the wake.** Watch for an elasmosaur or mosasaur crossing ahead. Follow the blue foam on the water using the steering keys or a drag. Riding the wake accelerates the board and earns **2 amber per 12 m**. Your distance carries across the three encounters in a ride. Jumping or drifting outside the foam stops the meter until you return.

| The Lost Coast | The Ice Passage |
| --- | --- |
| ![An elasmosaur crossing the channel](Preview/Elasmosaur.jpg) | ![A mosasaur surfacing in Mammoth Fjord](Preview/Mosasaur.jpg) |

## Jump for gold coins

Follow the five gold coins along the path of your jump. On both levels, launch straight ahead, cross the first turquoise boost, then press **Space** or tap at the gold prompt. The first trail runs from **64 m to 80 m**. Later trails follow the bends. You can steer in the air.

Each coin adds **2 amber** as you pass it. A whole trail pays **10 amber**, or **15 amber** when you also clear an ice shelf. A late jump can still pick up the last few coins. Riding underneath earns no gold. The Lost Coast has 12 trails (60 coins) and The Ice Passage has 15 (75 coins).

| The first trail | The gear shop |
| --- | --- |
| ![Five coins rising and falling along the surfer’s path](Preview/Coins.jpg) | ![Six upgrades with their current ranks and prices](Preview/Gear.jpg) |

## Upgrade gear

From the harbor or results screen, press **G**. Use the arrows to select gear, **Enter** to buy a rank and **Esc** to return. On touch screens, open **Upgrade gear** from the harbor and tap a price. Each item has four ranks costing **12, 30, 55 and 85 amber**. The original three items keep their ranks when you update.

| Gear | Benefit per rank |
| --- | --- |
| Springs | Jump 10% higher with the same time in the air. |
| Magnet | Reach 0.5 m farther sideways for coins and amber. You still have to jump for coins. |
| Guard rails | Lose 15% less speed on impact with a reef, floe or shelf. |
| Sling | Launch 2 m/s faster. |
| Hull | Reduce water drag by 7.5%. |
| Fin | Turn more sharply and increase maximum lateral speed by 1.7 m/s. |

## Level 2 · The Ice Passage

![The Ice Passage at dawn](Preview/IceHarbor.jpg)

Choose **Level 2** at the harbor or press **2**. After finishing The Lost Coast, **Enter** takes you straight to the second harbor. Hold **Space** and release when the bar turns turquoise.

The new slalom starts in **Mammoth Fjord**, dives under the ice of **Crystal Vault** at 500 m and emerges into **Aurora Sound** at 1,000 m. Steer between the ice floes. A low ice shelf spans the channel at 260, 740 and 1,220 m. Watch for the countdown and jump on the gold prompt. Each clean jump earns **5 amber** and saves your speed.

| Crystal Vault | Aurora Sound |
| --- | --- |
| ![Surfing toward the cave exit](Preview/Vault.jpg) | ![Approaching the last shelf under the northern lights](Preview/Aurora.jpg) |

## Ride

Using the Mac preview or an external keyboard on iPhone or iPad? Hold **Space** until the bar turns turquoise, then release to launch.

| Action | Keyboard |
| --- | --- |
| Choose a level at the harbor | **1** for The Lost Coast or **2** for The Ice Passage |
| Steer | Hold **←** or **→**, or use **A** and **D**. Release to hold your line. |
| Jump | **Space**, **↑** or **W** |
| Gear shop | **G** to open, **arrows** to select, **Enter** to buy one rank |
| Pause or resume | **Esc** or **P** |
| Cancel a charge or close a menu | **Esc** |
| Continue after a ride | **Enter** advances after a Level 1 win, or returns you to the current harbor |

With touch or a mouse, hold the launch button until the bar turns turquoise, then release. Drag sideways on the water to steer. Tap, click or flick upward to jump a reef, floe or ice shelf. Aim to land on the turquoise chevrons. Flying over one costs you its boost.

## Level 1 · The Lost Coast

Follow the amber trails through **Fern Strait**, **Thunder Arch** at 500 m and **Ember Reach** at 1,000 m. This is one continuous crossing. The counter at bottom left shows the distance to the next region or the 1,500 m finish. If you stay on a collision course, the reef prompt marks a good time to jump. Steering around the rocks keeps the board low for the next current.

Pause and choose **End & collect** to bank a partial ride. Each level has its own distance record. Your amber and upgrades carry over between levels. The game remembers your last harbor and preferences on this device. Interrupted runs pause while the app remains in memory.

![Following an amber trail](Preview/Run.jpg)

| Thunder Arch | Ember Reach |
| --- | --- |
| ![Jumping near the storm front](Preview/Thunder.jpg) | ![Racing past a volcanic island at sunset](Preview/Ember.jpg) |

## Build

Open **Tidefall.xcodeproj** with Xcode 16 or newer, select the **Tidefall** scheme and run on an iOS 17+ iPhone or iPad simulator in landscape. For hardware, select your signing team and an available bundle identifier. If the Metal compiler is missing, use [Xcode Components](https://developer.apple.com/documentation/xcode/downloading-and-installing-additional-xcode-components). There are no package dependencies or services to configure.

The [iOS workflow](.github/workflows/ios.yml) is set up for public main-branch pushes or manual dispatch. It checks the Swift simulation, builds for Simulator, checks bundled resources, launches The Lost Coast on iPhone and The Ice Passage on iPad, and retains launch screenshots for one day. No distribution signing or deployment is performed.

## Local checks and preview

On a Mac with current Swift command-line tools, run these scripts from the repository root.

- `bash Tests/check.sh` exercises keyboard and touch controls, both courses, full shortcut and wake runs, precision landing windows, sequential coin pickups at starting and maximum gear ranks, shelf timing and rewards, jump physics, interruptions, purchases, save recovery, replay and the instrument buffers.
- `bash Tests/motion.sh` checks the Metal renderer on a Mac with a GPU. It holds time still, changes distance and measures the direction of water and shoreline movement in all six regions.
- `bash Tests/capture.sh` renders 45 screen states in `.build/frames`. The illustrations here are compressed examples of those macOS renders.
- `bash Tests/preview.sh` builds **Tidefall Preview.app** for the current Mac. Move any previous preview aside before rebuilding.

The Mac preview uses the same SwiftUI game and Metal ocean as iOS. It compiles the bundled shader while the harbor is showing. Haptics are available on supported iOS hardware. The simulator and real hardware are still needed to qualify touch response, frame pacing, speaker mix and interruptions. The generated `.build` directory and local preview app are disposable after testing.

## Inside the game

- **Voyage.swift** runs the physics in 1/120-second steps. Each course supplies both projected artwork and collision checks.
- **Seascape.swift** projects [icebergs, sea stacks, reefs and distant panoramas](ART.md) at different depths. **OceanRenderer.swift** and **Water.metal** project the view onto the waves. The water texture moves with board travel and steering, while wind ripples evolve over time.
- **Instrument.swift** creates the musical notes and effects in memory. The pulse follows speed, the harmony changes along the coast, and amber pickups and current chains play additional notes. The mix responds to the board's turn and height. Music, effects and haptics have independent controls.
- **Keyboard.swift** handles physical keyboards. **Session.swift** coordinates input, fixed steps, audio and local rewards. **Interface.swift** draws the controls and menus.

The game works offline, with no advertising, tracking, accounts or in-app purchases. The [privacy manifest](Tidefall/PrivacyInfo.xcprivacy) declares app-local preferences and elapsed-time measurement under [Apple's API reason categories](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype).
