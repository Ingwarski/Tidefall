import SwiftUI

extension TidefallView {
    func harborActions(_ size: CGSize) -> some View {
        let narrow = size.width < 690
        let keyboard = game.hasKeyboard
        return HStack(spacing:narrow ? 5 : 10) {
            clubButton("Surf Club",symbol:"seal.fill",key:"B",selected:true) { game.show(.club) }
            if game.canRideAtNight {
                clubButton(narrow ? "" : "Night",symbol:game.ride.night ? "moon.stars.fill" : "moon",
                           key:"N",selected:game.ride.night,action:game.toggleNight)
                    .accessibilityLabel("Night ride")
                    .accessibilityValue(game.ride.night ? "On" : "Off")
            }
            if let rival = game.rival {
                let time = String(format:"%.2f s",rival.time)
                clubButton(narrow ? "" : time,symbol:"stopwatch",key:"R",selected:game.book.collection.ghost,
                           action:game.toggleGhost)
                    .accessibilityLabel("Race your ghost, " + time)
                    .accessibilityValue(game.book.collection.ghost ? "On" : "Off")
                    .help(keyboard ? "Race your fastest ride  ·  R" : "Race your fastest ride")
            }
        }
    }

    private func clubButton(_ title: String, symbol: String, key: String,
                            selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            HStack(spacing:6) {
                Image(systemName:symbol)
                if !title.isEmpty { Text(title) }
                if game.hasKeyboard { Text(key).foregroundStyle(.white.opacity(0.77)).font(.caption) }
            }
            .font(.system(size:14,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.86)
            .foregroundStyle(selected ? Color.aqua : Color.pearl)
            .padding(.horizontal,12).frame(minWidth:44,minHeight:40)
            .background(Color.ink.opacity(0.77),in:Capsule())
            .overlay(Capsule().stroke((selected ? Color.aqua : Color.pearl).opacity(0.57),lineWidth:0.8))
            .frame(minHeight:46).contentShape(Capsule())
        }
    }

    @ViewBuilder func rideActions(_ size: CGSize, inset: CGFloat) -> some View {
        let v = game.ride
        if v.canTrick {
            HStack(spacing:7) {
                ForEach(Trick.allCases,id:\.self) { move in
                    Button { game.perform(move) } label: {
                        HStack(spacing:5) {
                            if game.hasKeyboard { Text(move.key).foregroundStyle(Color.gold) }
                            Text(move.name)
                        }.font(.system(size:14,weight:.bold))
                            .padding(.horizontal,size.width < 690 ? 7 : 13).frame(minHeight:44)
                            .background(Color.ink.opacity(0.91),in:Capsule())
                            .overlay(Capsule().stroke(Color.gold.opacity(0.68)))
                    }
                }
            }.position(x:size.width/2,y:size.height-27)
        }
        if v.event != .none || v.caveVisible || v.underground {
            challengeHint(v,short:size.width < 690)
                .frame(maxWidth:max(180,min(340,size.width-262)))
                .position(x:size.width/2,y:inset+65).allowsHitTesting(false)
        }
    }

    private func challengeHint(_ v: Voyage, short: Bool) -> some View {
        let cave = v.passage
        let approaching = v.caveVisible
        let gap = (approaching ? cave.mouth : cave.crystal)-v.x
        let guide = abs(gap) <= v.caveRadius ? "Hold steady" : (gap < 0 ? "← Left" : "Right →")
        let jump = game.hasKeyboard ? "Space" : "Jump"
        let tint: Color = v.caveJump ? .gold : (v.peril.danger > 0.64 ? .orange : .aqua)
        return VStack(spacing:4) {
            if v.event != .none {
                if let block = v.strikeWarning {
                    let atRisk = block.hits(v.x)
                    let turn = block.channel < v.x ? "← Left" : "Right →"
                    // The first warning can arrive a few metres before
                    // the gold exit. Steering early would cancel the shortcut.
                    let hint = v.onShortcut ? "Hold gold" : (atRisk ? turn : "Clear")
                    Label("\(block.name)  ·  \(Int(ceil(block.z-v.distance))) m  ·  " + hint,systemImage:block.symbol)
                        .foregroundStyle(atRisk ? Color.orange : Color.aqua)
                } else {
                    Text(v.event.name + "  ·  " + (short ? "Catch currents" : v.event.hint))
                }
                GeometryReader { g in
                    ZStack(alignment:.leading) {
                        Capsule().fill(.white.opacity(0.21))
                        Capsule().fill(tint).frame(width:g.size.width*v.peril.danger)
                    }
                }.frame(height:4)
            } else if cave.entry-v.distance > 40 {
                let arrow = gap < 0 ? "←" : "→"
                Label("\(cave.name)  ·  \(Int(ceil(cave.entry-v.distance))) m  \(arrow)",systemImage:"diamond.fill")
            } else if v.distance < cave.gem {
                let title = v.caveJump ? "Cave \(cave.index+1)  ·  " + jump : (approaching ? cave.name : "Crystal \(cave.index+1)")
                Label(title + "  ·  " + guide,systemImage:"diamond.fill")
            } else {
                Text(v.crystals.contains(cave.index) ? "Crystal recovered" : "Back to open water")
            }
        }
        .lineLimit(1).minimumScaleFactor(0.74).font(.system(size:13,weight:.semibold))
        .foregroundStyle(tint).padding(.vertical,6).padding(.horizontal,14)
        .background(Color.ink.opacity(0.79),in:RoundedRectangle(cornerRadius:14))
    }

    @ViewBuilder func exploits(_ v: Voyage, compact: Bool) -> some View {
        let counts = [v.trickCount > 0 ? "\(v.trickCount) " + (v.trickCount == 1 ? "trick" : "tricks") : "",
                      v.nearMisses > 0 ? "\(v.nearMisses) " + (v.nearMisses == 1 ? "close pass" : "close passes") : "",
                      v.treasure ? "\(v.crystals.count)/\(Passage.count) crystals" : "",
                      v.peril.escapes > 0 ? "\(v.peril.escapes) " + (v.peril.escapes == 1 ? "escape" : "escapes") : ""].filter { !$0.isEmpty }
        if !counts.isEmpty || v.arrived || !v.stamps.isEmpty {
            VStack(spacing:compact ? 2 : 5) {
                if !counts.isEmpty { Text(counts.joined(separator:"  ·  ")) }
                if !v.stamps.isEmpty {
                    let bonus = v.stamps.reduce(0) { $0+$1.bonus }
                    Label(v.stamps.map(\.name).joined(separator:"  ·  ")+"  +\(bonus)",systemImage:"seal.fill")
                        .foregroundStyle(Color.gold)
                }
                if v.arrived {
                    let time = String(format:"%.2f s",v.time)
                    let best = v.newBestTime ? "Fastest ride" : "Ride time"
                    Text(best + "  " + time + (v.night ? "  ·  Moonlight" : "  ·  Night unlocked"))
                        .foregroundStyle(Color.aqua)
                }
            }
            .font(.system(size:compact ? 13 : 15,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.78)
        }
    }
}
