#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -swift-version 5 -parse-as-library -module-cache-path .build/modules \
    Tidefall/{Voyage,Instrument,Keyboard,Session}.swift Tests/{Checks,KeyboardChecks,IceChecks,AirChecks}.swift -o .build/checks
.build/checks
plutil -lint Tidefall/PrivacyInfo.xcprivacy Tidefall.xcodeproj/{project.pbxproj,Launch.plist}
for path in Tidefall/Resources/Art/{dawn,storm,ember,fjord,vault,aurora}.jpg Tidefall/Resources/Art/{rider,reef,stacks,bergs}.png Tidefall/Assets.xcassets/AppIcon.appiconset/Tidefall.png; do
    test -s "$path"
    sips -g pixelWidth "$path" | grep -q 'pixelWidth: [1-9]'
done
# These pixel coordinates define the three source rectangles used in Artwork.
atlas=$(sips -g pixelWidth -g pixelHeight Tidefall/Resources/Art/bergs.png)
grep -q 'pixelWidth: 1280$' <<<"$atlas"
grep -q 'pixelHeight: 558$' <<<"$atlas"
echo "PASS ice atlas dimensions"
