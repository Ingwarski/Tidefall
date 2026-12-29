# Tidefall — The Lost Coast

![Tidefall launch screen, overlooking Fern Strait](Preview/Harbor.jpg)

One board, one launch, 1,500 metres of prehistoric coastline. Use the current to reach the far side of an island before the board slows down. A strong start helps, but reading the water matters more. Every stretch can be cleared on the starting board.

## Ride

Using the Mac preview or an external keyboard on iPhone or iPad? Hold **Space** until the bar turns turquoise, then release to launch.

| Action | Keyboard |
| --- | --- |
| Steer | Hold **←** or **→**, or use **A** and **D**. Release to hold your line. |
| Jump | **Space**, **↑** or **W** |
| Pause or resume | **Esc** or **P** |
| Cancel a charge or close a menu | **Esc** |
| Return to launch after a ride | **Enter** |

With touch or a mouse, hold the launch button until the bar turns turquoise, then release. Drag sideways on the water to steer. Tap, click or flick upward to jump a reef. Aim to land on the turquoise chevrons. Flying over one costs you its boost.

Follow the amber trails through **Fern Strait**, **Thunder Arch** at 500 m and **Ember Reach** at 1,000 m. This is one continuous crossing. The counter at bottom left shows the distance to the next region or the 1,500 m finish. If you stay on a collision course, the reef prompt marks a good time to jump. Steering around the rocks keeps the board low for the next current.

Amber rewards let you strengthen the sling, reduce drag on the hull or fit a faster-turning fin. Pause to bank a partial ride. Best distance, amber, gear and preferences stay on the device. Interrupted runs pause while the app remains in memory.

![Following an amber trail](Preview/Run.jpg)

| Thunder Arch | Ember Reach |
| --- | --- |
| ![Jumping near the storm front](Preview/Thunder.jpg) | ![Racing past a volcanic island at sunset](Preview/Ember.jpg) |

## Build

Open **Tidefall.xcodeproj** with Xcode 16 or newer, select the **Tidefall** scheme and run on an iOS 17+ iPhone or iPad simulator in landscape. For hardware, select your signing team and an available bundle identifier. If the Metal compiler is missing, use [Xcode Components](https://developer.apple.com/documentation/xcode/downloading-and-installing-additional-xcode-components). There are no package dependencies or services to configure.

The [iOS workflow](.github/workflows/ios.yml) is set up for public main-branch pushes or manual dispatch. It checks the Swift simulation, builds for Simulator, checks bundled resources, starts both device families and retains launch screenshots for one day. No distribution signing or deployment is performed.

## Local checks and preview

On a Mac with current Swift command-line tools, run these scripts from the repository root.

- `bash Tests/check.sh` exercises keyboard and touch controls, the course, jump physics, interruptions, purchases, save recovery, replay and the instrument buffers.
- `bash Tests/motion.sh` checks the Metal renderer on a Mac with a GPU. It holds time still, changes distance and measures the direction of water and shoreline movement in all three regions.
- `bash Tests/capture.sh` renders twelve fixed screen states in `.build/frames`. The illustrations here are compressed examples of those macOS renders.
- `bash Tests/preview.sh` builds **Tidefall Preview.app** for the current Mac. Move any previous preview aside before rebuilding.

The Mac preview uses the same SwiftUI game and Metal ocean as iOS. It compiles the bundled shader while the harbor is showing. Haptics are available on supported iOS hardware. The simulator and real hardware are still needed to qualify touch response, frame pacing, speaker mix and interruptions. The generated `.build` directory and local preview app are disposable after testing.

## Inside the game

- **Voyage.swift** runs the physics in 1/120-second steps. A shared course supplies both projected artwork and collision checks.
- **Seascape.swift** projects [sea stacks, reefs and distant panoramas](ART.md) at different depths. **OceanRenderer.swift** and **Water.metal** project the view onto the waves. The water texture moves with board travel and steering, while wind ripples evolve over time.
- **Instrument.swift** creates the musical notes and effects in memory. The pulse follows speed, the harmony changes along the coast, and amber pickups and current chains play additional notes. The mix responds to the board's turn and height. Music, effects and haptics have independent controls.
- **Keyboard.swift** handles physical keyboards. **Session.swift** coordinates input, fixed steps, audio and local rewards. **Interface.swift** draws the controls and menus.

The game works offline, with no advertising, tracking, accounts or in-app purchases. The [privacy manifest](Tidefall/PrivacyInfo.xcprivacy) declares app-local preferences and elapsed-time measurement under [Apple's API reason categories](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype).
