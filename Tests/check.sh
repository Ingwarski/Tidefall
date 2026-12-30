#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -swift-version 5 -parse-as-library -module-cache-path .build/modules \
    Tidefall/{Voyage,Channels,Expedition,Ghost,Peril,Legends,Instrument,TideScore,Keyboard,Session}.swift Tests/{Checks,KeyboardChecks,IceChecks,AirChecks,SurfChecks,BoardChecks,IcefallChecks,LayoutChecks,CrashChecks,SpeedRideChecks,PerilChecks,GhostChecks,LegendChecks,PassageChecks}.swift -o .build/checks
.build/checks
plutil -lint Tidefall/PrivacyInfo.xcprivacy Tidefall.xcodeproj/{project.pbxproj,Launch.plist}
for path in Tidefall/Resources/Art/{dawn,storm,ember,fjord,vault,aurora,mangrove,canyon,ruins,tempest,geode,caldera,frost,comet}.jpg Tidefall/Resources/Art/{rider,reef,stacks,bergs,giants,hazards,aerials,carves,calving,strikes,islands,barriers}.png Tidefall/Assets.xcassets/AppIcon.appiconset/Tidefall.png; do
    test -s "$path"
    sips -g pixelWidth "$path" | grep -q 'pixelWidth: [1-9]'
done
strikes=$(sips -g pixelWidth -g pixelHeight -g hasAlpha Tidefall/Resources/Art/strikes.png)
grep -q 'pixelWidth: 1774$' <<<"$strikes"
grep -q 'pixelHeight: 887$' <<<"$strikes"
grep -q 'hasAlpha: yes$' <<<"$strikes"
echo "PASS wave and lava bomb dimensions and transparency"
# These pixel coordinates define the three source rectangles used in Artwork.
atlas=$(sips -g pixelWidth -g pixelHeight Tidefall/Resources/Art/bergs.png)
grep -q 'pixelWidth: 1280$' <<<"$atlas"
grep -q 'pixelHeight: 558$' <<<"$atlas"
echo "PASS ice atlas dimensions"
for atlas in giants aerials hazards carves calving; do
    metadata=$(sips -g pixelWidth -g pixelHeight -g hasAlpha "Tidefall/Resources/Art/$atlas.png")
    grep -q 'pixelWidth: 1254$' <<<"$metadata"
    grep -q 'pixelHeight: 1254$' <<<"$metadata"
    grep -q 'hasAlpha: yes$' <<<"$metadata"
    echo "PASS $atlas atlas dimensions and transparency"
done
for path in Tidefall/Resources/Art/{mangrove,canyon,ruins,tempest,geode,caldera,frost,comet}.jpg; do
    sheet=$(sips -g pixelWidth -g pixelHeight "$path")
    grep -q 'pixelWidth: 1024$' <<<"$sheet"
    grep -q 'pixelHeight: 1536$' <<<"$sheet"
done
islands=$(sips -g pixelWidth -g pixelHeight -g hasAlpha Tidefall/Resources/Art/islands.png)
grep -q 'pixelWidth: 1536$' <<<"$islands"
grep -q 'pixelHeight: 1024$' <<<"$islands"
grep -q 'hasAlpha: yes$' <<<"$islands"
echo "PASS eight panorama sheets and six island cutouts"
barriers=$(sips -g pixelWidth -g pixelHeight -g hasAlpha Tidefall/Resources/Art/barriers.png)
grep -q 'pixelWidth: 1254$' <<<"$barriers"
grep -q 'pixelHeight: 1254$' <<<"$barriers"
grep -q 'hasAlpha: yes$' <<<"$barriers"
echo "PASS jump barrier dimensions and transparency"
