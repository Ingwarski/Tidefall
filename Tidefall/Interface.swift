import SwiftUI

extension Color {
    static let pearl = Color(red:1,green:0.97,blue:0.87)
    static let gold = Color(red:1,green:0.77,blue:0.36)
    static let ink = Color(red:0.025,green:0.085,blue:0.10)
    static let aqua = Color(red:0.49,green:0.99,blue:0.90)
}

private struct SunSeal: View {
    var body: some View {
        Canvas { ctx, s in
            let unit = s.height / 42
            ctx.scaleBy(x:unit,y:unit)
            var p = Path()
            p.addArc(center:CGPoint(x:36,y:23),radius:11,startAngle:.degrees(180),endAngle:.zero,clockwise:false)
            for n in 0...12 {
                let a = Double(n)*Double.pi/12.0
                let r = n%2 == 0 ? 21.0 : 18.0
                p.move(to:CGPoint(x:36+cos(a)*14,y:23-sin(a)*14))
                p.addLine(to:CGPoint(x:36+cos(a)*r,y:23-sin(a)*r))
            }
            for i in 0..<3 {
                let y = 26.0 + Double(i)*5
                let l = 32.0 - 7*Double(i)
                p.move(to:CGPoint(x:36-l,y:y))
                p.addCurve(to:CGPoint(x:36+l,y:y),control1:CGPoint(x:29,y:y-5),control2:CGPoint(x:41,y:y+5))
            }
            ctx.stroke(p, with:.color(.gold),style:StrokeStyle(lineWidth:1.45,lineCap:.round))
        }.aspectRatio(72.0/42,contentMode:.fit).accessibilityHidden(true)
    }
}

struct RoundControl: View {
    let symbol: String, name: String
    var action: () -> Void
    var body: some View {
        Button(action:action) {
            Image(systemName:symbol)
                .font(.system(size:18,weight:.medium))
                .frame(width:46,height:46)
                .background(Color.ink.opacity(0.65),in:Circle())
                .overlay(Circle().stroke(Color.pearl.opacity(0.38),lineWidth:0.8))
                .contentShape(Circle())
        }.accessibilityLabel(name)
    }
}

struct AmberCount: View {
    let count: Int
    var body: some View {
        HStack(spacing:7) {
            Image(systemName:"diamond.fill").foregroundStyle(Color.gold).font(.system(size:14))
            Text(String(count)).font(.system(size:17,weight:.semibold).monospacedDigit())
        }.padding(.horizontal,16).frame(height:38)
            .background(Color.ink.opacity(0.73),in:Capsule())
            .overlay(Capsule().stroke(Color.gold.opacity(0.38),lineWidth:0.8))
            .accessibilityElement(children:.ignore).accessibilityLabel("\(count) amber")
    }
}

private struct GoldButton: View {
    var text: String, symbol: String
    var body: some View {
        HStack(spacing:12) {
            Image(systemName:symbol)
            Text(text)
        }
        .lineLimit(1).minimumScaleFactor(0.78)
        .font(.system(size:17,weight:.bold))
        .foregroundStyle(Color.ink)
        .padding(.horizontal,12)
        .frame(maxWidth:.infinity,minHeight:50)
        .background(LinearGradient(colors:[Color(red:1,green:0.85,blue:0.55),.gold],
                                   startPoint:.top,endPoint:.bottom),in: Capsule())
        .overlay(Capsule().stroke(Color.pearl.opacity(0.7),lineWidth:1))
        .shadow(color:.black.opacity(0.3),radius:12,y:5)
    }
}

private struct LaunchPad: View {
    @ObservedObject var game: Session
    let compact: Bool
    @GestureState private var drawing = false
    var body: some View {
        let armed = game.screen == .drawing
        let ready = game.tension >= 0.92
        let prompt = game.hasKeyboard ? (compact ? "Hold Space" : "Hold Space to launch") : "Hold to launch"
        ZStack {
            GoldButton(text:armed ? (ready ? "Release now!" : "Keep holding") : prompt,
                       symbol:armed ? "arrow.up" : "play.fill")
            if armed {
                GeometryReader { frame in
                    Capsule().fill(Color.ink.opacity(0.8))
                    Capsule().fill(ready ? Color.aqua : Color.gold)
                        .frame(width:frame.size.width*game.tension)
                    Rectangle().fill(.white).frame(width:2,height:12).offset(x:frame.size.width*0.92,y:-3)
                }.frame(height:6).padding(.horizontal,10).offset(y:37)
            }
        }
        .contentShape(Capsule())
        .gesture(DragGesture(minimumDistance:0)
            .updating($drawing) { _,state,_ in state = true }
            .onChanged { _ in game.beginDraw() }
            .onEnded { _ in game.release() })
        .onChange(of:drawing) { _,down in
            if !down { game.cancelDraw() }
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Launch")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { game.accessibleLaunch() }
    }
}

private struct Helm: View {
    @ObservedObject var game: Session
    let size: CGSize
    @GestureState private var held = false
    var body: some View {
        Color.clear.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0)
                .updating($held) { _,state,_ in state = true }
                .onChanged { p in
                    let dx = p.translation.width / min(size.width*0.29, size.height*0.59)
                    game.drag(offset:dx * Voyage.width, up:p.translation.height < -min(38,size.height*0.084))
                }
                .onEnded { p in
                    game.endDrag(tap:hypot(p.translation.width,p.translation.height) < 9)
                })
            .onChange(of:held) { _,down in if !down { game.endDrag(tap:false) } }
            .accessibilityElement(children:.ignore).accessibilityLabel("Surf")
            .accessibilityAction(named:"Jump") { game.leap() }
            .accessibilityAdjustableAction { dir in
                game.steer(game.ride.x + (dir == .increment ? 2.5 : -2.5))
            }
    }
}

struct TidefallView: View {
    @ObservedObject var game: Session
    var live = false
    @Environment(\.accessibilityReduceMotion) var reduced
    private var wipeout: Bool { game.screen == .logbook && !reduced && game.ride.animatingCrash }
    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            Seascape(ride:game.ride,clock:game.clock,title:game.isTitle,tension:game.tension,still:reduced,live:live,
                     boardTier:game.book.boardTier)
                .ignoresSafeArea()
            if game.screen == .harbor || game.screen == .drawing {
                GeometryReader { g in
                    let portrait = g.size.height > g.size.width
                    LinearGradient(stops:[.init(color:.black.opacity(0.57),location:0),
                                      .init(color:.black.opacity(0.29),location:0.29),
                                      .init(color:.clear,location:0.54)],startPoint:portrait ? .top : .leading,endPoint:portrait ? .bottom : .trailing)
                }.ignoresSafeArea().allowsHitTesting(false)
            } else if game.screen != .riding && !wipeout {
                Color.ink.opacity(0.68).ignoresSafeArea()
            }
            GeometryReader { frame in
                let size = frame.size
                switch game.screen {
                case .harbor,.drawing: harbor(size)
                case .riding: gauges(size)
                case .outfitter: outfitter(size)
                case .club: ClubView(game:game,size:size)
                case .logbook where wipeout:
                    Button { game.ride.advanceCrash(Voyage.crashDuration) } label: {
                        Color.clear.contentShape(Rectangle())
                    }.accessibilityLabel("Show results")
                default: panel(size)
                }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.pearl)
        .preferredColorScheme(.dark)
    }

    private func harbor(_ size: CGSize) -> some View {
        let portrait = size.height > size.width
        let unit = portrait ? min(size.width*0.65,size.height*0.47,490) : min(size.width*0.38,size.height*0.83,490)
        let pad = max(12.0,min(32,size.height*0.043))
        let level = game.ride.level
        let accent: Color = level.isPolar ? .aqua : .gold
        return ZStack {
            HStack(spacing:10) {
                AmberCount(count:game.book.bank)
                Spacer()
                harborActions(size)
                RoundControl(symbol:"questionmark",name:"How to ride") { game.show(.guide) }
                RoundControl(symbol:"gearshape",name:"Settings") { game.show(.settings) }
            }.padding(pad).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topTrailing)
                .opacity(game.screen == .drawing ? 0 : 1)
                .allowsHitTesting(game.screen != .drawing)
            VStack(spacing:0) {
                if level != .coast {
                    Image(systemName:level.symbol).font(.system(size:unit*0.12,weight:.light))
                        .foregroundStyle(accent).frame(height:unit*0.137)
                        .shadow(color:.ink,radius:5).accessibilityHidden(true)
                } else {
                    SunSeal().frame(height:unit*0.137)
                }
                Text("TIDEFALL")
                    .font(.custom("Baskerville-SemiBold",size:unit*0.202))
                    .tracking(unit*0.009)
                    .lineLimit(1).minimumScaleFactor(0.67)
                    .shadow(color:.black.opacity(0.55),radius:8,y:2)
                    .padding(.top,unit*0.012)
                HStack(spacing:unit*0.04) {
                    Rectangle().frame(height:0.7)
                    Text(level.title.uppercased()).font(.system(size:max(10,unit*0.035),weight:.semibold))
                        .tracking(unit*0.012).lineLimit(1).minimumScaleFactor(0.76).layoutPriority(1)
                    Rectangle().frame(height:0.7)
                }.foregroundStyle(accent)
                    .frame(width:unit*0.88).shadow(color:.black,radius:3)
                Spacer().frame(height:portrait ? 32 : min(64,size.height*0.115))
                LaunchPad(game:game,compact:unit < 285).frame(width:max(185,unit*0.80))
                if game.screen != .drawing {
                    Button { game.show(.outfitter) } label: {
                        Label(game.hasKeyboard ? "Upgrade gear  ·  G" : "Upgrade gear",systemImage:"arrow.up.circle")
                            .font(.system(size:15,weight:.medium))
                            .frame(minWidth:148,minHeight:44).contentShape(Rectangle())
                    }.shadow(radius:4).padding(.top,7)
                } else { Color.clear.frame(height:51) }
            }
            .frame(width:unit)
            .position(x:portrait ? size.width/2 : size.width*0.233+pad*0.3,
                      y:size.height*(portrait ? 0.315 : 0.516))
            if game.screen == .harbor {
                VStack(alignment:.trailing,spacing:9) {
                    let best = game.best(for:game.ride.level)
                    if best > 0 {
                        Label("Best  \(best) m",systemImage:"flag.checkered")
                            .font(.system(size:14,weight:.medium)).shadow(color:.black,radius:4)
                            .padding(.trailing,10)
                    }
                    levelPicker(level, accent:accent, width:min(238,size.width*0.355))
                }.padding(pad).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomTrailing)
            }
        }
        .frame(width:size.width,height:size.height)
    }

    private func levelPicker(_ level: Level, accent: Color, width: CGFloat) -> some View {
        let total = Level.allCases.count
        let barriers = level.barrierCount
        return HStack(spacing:0) {
            levelArrow(-1)
            Menu {
                ForEach(Level.allCases,id:\.rawValue) { option in
                    Button { game.select(option) } label: {
                        Label("\(option.rawValue)  \(option.title)",
                              systemImage:option == level ? "checkmark" : option.symbol)
                    }
                }
            } label: {
                Color.clear.frame(width:width-88,height:44).contentShape(Capsule())
            }
            #if os(macOS)
            .menuStyle(.borderlessButton)
            #endif
            .menuIndicator(.hidden)
            .frame(width:width-88,height:44)
            .overlay {
                VStack(spacing:1) {
                    HStack(spacing:5) {
                        Text("Level \(level.rawValue)/\(total)")
                            .font(.system(size:14,weight:.bold)).monospacedDigit()
                        Image(systemName:"chevron.down").font(.system(size:9,weight:.bold))
                    }
                    Text(barriers == 0 ? "No barriers" : "\(barriers) barriers")
                        .font(.system(size:11,weight:.medium))
                }
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth:.infinity,minHeight:44)
                .foregroundStyle(Color.ink)
                .background(accent,in:Capsule())
                .allowsHitTesting(false)
            }
            .accessibilityLabel("Level \(level.rawValue) of \(total), \(level.title), \(barriers) barriers")
            .accessibilityHint("Choose any level")
            levelArrow(1)
        }
        .padding(.vertical,3)
        .frame(width:width)
        .background(Color.ink.opacity(0.87),in:Capsule())
        .overlay(Capsule().stroke(Color.pearl.opacity(0.45),lineWidth:0.8))
    }

    private func levelArrow(_ direction: Int) -> some View {
        Button { game.cycleLevel(direction) } label: {
            Image(systemName:direction < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size:16,weight:.semibold))
                .frame(width:44,height:44).contentShape(Rectangle())
        }
        .accessibilityLabel(direction < 0 ? "Previous level" : "Next level")
    }

    private func gauges(_ size: CGSize) -> some View {
        let ride = game.ride
        let pad = max(12.0, min(32,size.height*0.042))
        return ZStack {
            Helm(game:game,size:size)
            VStack(spacing:6) {
                HStack(alignment:.top) {
                    VStack(alignment:.leading,spacing:0) {
                        Text("\(Int(ride.distance)) m").font(.system(size:30,weight:.semibold,design:.rounded)).monospacedDigit()
                        Text("\(ride.speedKPH) km/h").font(.system(size:15,weight:.medium)).monospacedDigit()
                        if let lead = ride.split {
                            Text(String(format:"Ghost  %+.2f s",lead))
                                .font(.system(size:13,weight:.semibold).monospacedDigit())
                                .foregroundStyle(lead >= 0 ? Color.aqua : Color.gold)
                        }
                    }.shadow(color:.black,radius:4)
                    Spacer()
                    AmberCount(count:ride.haul)
                    Color.clear.frame(width:46,height:46)
                }
                Spacer()
                HStack(alignment:.bottom) {
                    VStack(alignment:.leading,spacing:8) {
                        Text("\(ride.zone+1)/3  ·  \(ride.shore)")
                            .font(.system(size:15,weight:.semibold))
                        ZStack(alignment:.leading) {
                            Capsule().fill(.white.opacity(0.33))
                            Capsule().fill(Color.gold).frame(width:160*ride.distance/Voyage.goal)
                            ForEach(1...2,id:\.self) { n in
                                Circle().frame(width:6,height:6).offset(x:160*Double(n)/3-3)
                            }
                        }.frame(width:160,height:4)
                        Text("\(ride.nextShore) in \(ride.metresToNext) m")
                            .font(.system(size:13,weight:.medium).monospacedDigit())
                    }.shadow(color:.black,radius:3)
                    Spacer()
                    VStack(alignment:.trailing,spacing:6) {
                        // Keep rewards out of the steering and jump prompts, even
                        // when another takeoff follows immediately after a landing.
                        if ride.toastTime > 0 {
                            Text(ride.toast).foregroundStyle(Color.gold).font(.system(size:14,weight:.bold))
                        } else if let trick = ride.trick {
                            Text(trick.name).foregroundStyle(Color.aqua)
                        }
                        if ride.shortcutFlash > 0 {
                            Label("Shortcut  +\(ride.shortcutReward)",systemImage:"diamond.fill")
                                .foregroundStyle(Color.gold)
                                .accessibilityLabel("Shortcut, \(ride.shortcutReward) amber")
                        }
                        if ride.perfectFlash > 0 {
                            Label("Perfect landing",systemImage:"bolt.fill").foregroundStyle(Color.aqua)
                                .accessibilityLabel("Perfect landing, speed boost")
                        } else if ride.ridingWake {
                            Label("Wake  \(Int(ride.wakeMetres)) m",systemImage:"water.waves")
                                .monospacedDigit().foregroundStyle(Color.aqua)
                                .accessibilityLabel("\(Int(ride.wakeMetres)) metres in the wake, \(ride.wakeAmber) amber")
                        }
                        if ride.airCoins > 0 {
                            Label(ride.airCoins == 1 ? "1 coin" : "\(ride.airCoins) coins",systemImage:"circle.inset.filled")
                                .foregroundStyle(Color.gold).font(.system(size:15,weight:.semibold))
                        }
                        if ride.chain > 0 {
                            Text("Current ×\(ride.chain)").font(.system(size:17,weight:.semibold))
                                .foregroundStyle(Color.aqua)
                        }
                    }.font(.system(size:14,weight:.semibold)).shadow(color:.black,radius:3)
                }
            }.padding(pad).allowsHitTesting(false)
                .overlay(alignment:.topTrailing) {
                    // Reserve only the pause target. The rest of the HUD passes drags to the board.
                    RoundControl(symbol:"pause.fill",name:"Pause",action:game.pause).padding(pad)
                }
            rideActions(size,inset:pad)
            let cue = ride.coinCue(gear:game.book)
            if let hint = rideHint(ride,cue) {
                Text(hint.text)
                    .foregroundStyle(hint.tint)
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .font(.system(size:14,weight:.semibold))
                    .padding(.vertical,9).padding(.horizontal,16).background(Color.ink.opacity(0.73),in:Capsule())
                    .frame(maxWidth:max(150, size.width - 320))
                    .position(x:size.width/2,y:pad+22).allowsHitTesting(false)
            }
        }.frame(width:size.width,height:size.height)
    }

    private func rideHint(_ ride: Voyage, _ coins: Voyage.CoinCue?) -> (text: String, tint: Color)? {
        let ice = ride.level.isPolar
        let jump = game.hasKeyboard ? "Press Space" : "Tap to jump"
        if let wave = ride.animalWarning {
            if ride.jumpWindow {
                // A reef may guard the entry to the wake. Steering alone is
                // too late once the board is already in that rock's jump window.
                let action = game.hasKeyboard ? "Space + steer" : "Swipe up and"
                return (wave.direction > 0 ? "← \(action) left" : "\(action) right →", .gold)
            }
            return (wave.direction > 0 ? "← Avoid the \(wave.name.lowercased())" : "Avoid the \(wave.name.lowercased()) →", .gold)
        }
        if ride.shortcutJump { return ("Gold shortcut  ·  \(jump)", .gold) }
        if ride.jumpWindow {
            let hazard = ride.shelfAhead ? ride.level.barrierName : (ice ? "Ice floe" : "Reef")
            return ("\(hazard)  ·  \(jump)", .gold)
        }
        // Leave steering to the ice warning. The next coin can sit on
        // the opposite side, especially after a gold shortcut in Frostfall.
        let cue = ride.iceWarning == nil || coins == .jump ? coins : nil
        // In a fast sequence, never leave the previous reward or impact
        // covering the moment when the player should jump for the next trail.
        if cue?.takeoff != true {
            if ride.onShortcut { return ("Stay between the gold buoys", .gold) }
            if let fork = ride.upcomingFork, ride.distance < fork.rockZ {
                if ride.jumping && ride.distance > fork.entrance && abs(ride.x-fork.goldX) < Fork.radius {
                    return ("Stay between the gold buoys", .gold)
                }
                let route = "Shortcut +\(ride.shortcutReward)"
                return (fork.goldX < fork.safeX ? "← \(route)  ·  Safe →" : "← Safe  ·  \(route) →", .gold)
            }
            if let metres = ride.shelfWarning { return ("\(ride.level.barrierName) in \(metres) m", .pearl) }
            switch ride.landingCue {
            case .prepare: return ("Get ready to land on turquoise", .aqua)
            case .jump: return ("Perfect landing  ·  \(jump)", .gold)
            case nil: break
            }
            if ride.coinFlash > 0 {
                let coins = ride.lastCoins
                let shelf = ride.trailOverShelf ? ride.shelfReward : 0
                let reward = ride.lastTrailAmber + shelf
                let pickup = coins == Voyage.coinHeights.count ? "Full trail" : "\(coins)/\(Voyage.coinHeights.count) coins"
                let subject = (shelf > 0 ? "\(ride.level.barrierName) + " : "") + pickup
                return ("\(subject)  ·  +\(reward) amber", .aqua)
            }
            if ride.clearance > 0 && ride.shortcutFlash == 0 {
                if ride.clearedShelf { return ("\(ride.level.barrierName) cleared  ·  +\(ride.shelfReward) amber", .aqua) }
                return (ice ? "Ice floe cleared" : "Reef cleared", .aqua)
            }
        }
        switch cue {
        case .approach(let metres): return ("Coins in \(metres) m", .pearl)
        case .left: return ("←  Steer left for coins", .pearl)
        case .right: return ("Steer right for coins  →", .pearl)
        case .jumpLeft: return (game.hasKeyboard ? "Coins  ·  ← + Space" : "Swipe up and left", .gold)
        case .jumpRight: return (game.hasKeyboard ? "Coins  ·  → + Space" : "Swipe up and right", .gold)
        case .jump: return (game.hasKeyboard ? "Jump for coins  ·  Space" : "Tap to jump for coins", .gold)
        case nil: break
        }
        if let wake = ride.activeWake, !ride.jumping, !ride.ridingWake {
            return (wake.x(at:ride.distance) < ride.x ? "← Ride the blue wake" : "Ride the blue wake →", .aqua)
        }
        if ride.time < 5.5 && !ride.jumping && ride.airCoins == 0 {
            return (game.hasKeyboard ? "← → or A/D   ·   Space jumps   ·   Esc pauses" : "Drag to steer    ·    Tap to jump", .pearl)
        }
        return nil
    }

    private func panel(_ size: CGSize) -> some View {
        let compact = size.height < 450
        return VStack(spacing:compact ? 5 : 11) {
            switch game.screen {
            case .logbook:
                let level = game.ride.level
                let next = game.canAdvance ? level.next : nil
                let success = next == nil ? "Final crossing complete" : "Level \(level.rawValue) complete"
                switch game.ride.crash {
                case .reef: heading(level.isPolar ? "Ice floe collision" : "Reef collision")
                case .animal: heading((game.ride.activeWake?.name ?? "Animal") + " collision")
                case .caught: heading(game.ride.event.crashText)
                case .icefall: heading("Struck by falling ice")
                case .barrier: heading("\(level.barrierName) collision")
                case nil: heading(game.ride.arrived ? success : (game.newRecord ? "Personal best" : "Ride complete"))
                }
                Text("\(Int(game.ride.distance)) m").font(.system(size:compact ? 34 : 55,weight:.medium,design:.serif))
                HStack(spacing:22) {
                    Label("+\(game.ride.haul) amber",systemImage:"diamond.fill").foregroundStyle(Color.gold)
                    Text("Best chain  ×\(game.ride.longest)")
                }.font(.system(size:16,weight:.medium))
                if game.ride.airCoins > 0 {
                    let count = game.ride.airCoins
                    Label("\(count) jump \(count == 1 ? "coin" : "coins")  ·  \(game.ride.coinAmber) amber included",
                          systemImage:"circle.inset.filled")
                        .font(.system(size:14,weight:.medium)).foregroundStyle(Color.gold)
                }
                if game.ride.perfectLandings > 0 || game.ride.shortcuts > 0 || game.ride.wakeMetres >= 1 {
                    let landings = game.ride.perfectLandings, shortcuts = game.ride.shortcuts
                    HStack(spacing:16) {
                        Text("\(landings) perfect \(landings == 1 ? "landing" : "landings")")
                        Text("\(shortcuts) \(shortcuts == 1 ? "shortcut" : "shortcuts")")
                        Text("\(Int(game.ride.wakeMetres)) m in wake")
                    }.font(.system(size:14,weight:.medium)).lineLimit(1).minimumScaleFactor(0.82)
                }
                exploits(game.ride,compact:compact)
                HStack(spacing:14) {
                    if level.barrierCount > 0 {
                        Text("Barriers  \(game.ride.shelvesCleared)/\(level.barrierCount)")
                    }
                    if let next {
                        Text("Next  ·  \(next.title)")
                    }
                }
                .foregroundStyle(Color.aqua).font(.system(size:15,weight:.medium))
                .lineLimit(1).minimumScaleFactor(0.8)
                HStack(spacing:14) {
                    if game.canAdvance {
                        Button(action:game.harbor) { Text("Ride again").frame(maxWidth:.infinity,minHeight:50) }
                    } else {
                        Button { game.show(.outfitter) } label: { Text(game.hasKeyboard ? "Upgrade gear  ·  G" : "Upgrade gear").frame(maxWidth:.infinity,minHeight:50) }
                    }
                    Button(action:game.continueRide) {
                        GoldButton(text:(next.map { "Level \($0.rawValue)" } ?? "Ride again") + (game.hasKeyboard ? "  ↵" : ""),
                                   symbol:next?.symbol ?? "arrow.clockwise")
                    }
                }.frame(maxWidth:430)
            case .paused:
                heading("Paused")
                Text("\(Int(game.ride.distance)) m   ·   \(game.ride.shore)")
                Button(action:game.resume) { GoldButton(text:game.hasKeyboard ? "Resume  ·  Esc" : "Resume",symbol:"play.fill") }.frame(width:218)
                HStack(spacing:26) {
                    Button("Settings") { game.show(.settings) }
                    Button("End & collect",action:game.bankRun)
                }.frame(minHeight:44)
            case .settings:
                heading("Settings")
                setting("Music", \.music)
                setting("Sound effects", \.effects)
                setting("Haptics", \.haptics)
            case .guide:
                HStack {
                    heading(game.advancedTips ? "Surf Club" : "How to ride")
                    Spacer()
                    Button { game.advancedTips.toggle() } label: {
                        Label(game.advancedTips ? "Basics" : "Advanced",
                              systemImage:game.advancedTips ? "chevron.left" : "chevron.right")
                            .foregroundStyle(Color.aqua).padding(.horizontal,14)
                            .frame(minHeight:44).background(.white.opacity(0.10),in:Capsule())
                    }
                }
                VStack(alignment:.leading,spacing:compact ? 5 : 9) {
                    if !game.advancedTips {
                        tip("map",game.hasKeyboard ? "Choose a level with ← → or 1–9. Press 0 for level 10." : "Tap the level to choose a course, or use the arrows.")
                        tip("play.fill", game.hasKeyboard ? "Hold Space. Release when the bar turns turquoise." : "Hold to charge. Release when the bar turns turquoise.")
                        tip("arrow.left.and.right", game.hasKeyboard ? "Steer with ← and → or A and D. Esc or P pauses." : "Drag sideways to steer. Lift to hold your line.")
                        let level = game.ride.level
                        if level.barrierCount > 0 {
                            let action = game.hasKeyboard ? "Space, ↑ or W" : "Tap or swipe up"
                            tip(level.symbol,"\(action)  ·  \(level.barrierName) jump +\(game.book.shelfReward) amber")
                    } else {
                            tip("arrow.up", game.hasKeyboard ? "Jump reefs with Space, ↑ or W. Reach 1,500 m." : "Tap or swipe up to clear reefs. Reach 1,500 m.")
                        }
                        tip("circle.inset.filled","Jump for \(Voyage.coinValue) amber per coin. Land on turquoise for speed.")
                        tip("exclamationmark.triangle","Rocks, barriers, animals and falling ice end your ride.")
                        tip("arrow.triangle.branch","Jump between the gold buoys for \(game.book.shortcutReward) amber.")
                        tip("water.waves","Stay in the blue wake for \(game.book.wakeReward) amber every \(Voyage.wakeInterval) m.")
                    } else {
                        tip("wind",game.hasKeyboard ? "After jumping, press J to spin, K to flip or L to grab. Land to score." : "Jump and tap Spin, Flip or Grab before the crest. Land to score.")
                        tip("bolt.fill","Skim within one metre of a tail for amber. Two close passes trigger a boost.")
                        tip("exclamationmark.triangle.fill","Catch currents to escape sharks and disasters before the danger bar fills.")
                        tip("diamond.fill","Three caves per ride. Jump toward each arch and steer to its crystal.")
                        tip("seal.fill",game.hasKeyboard ? "B opens Surf Club. Earn stamps and equip boards." : "Earn stamps and equip boards in Surf Club.")
                        tip("moon.stars.fill",game.hasKeyboard ? "Finish to unlock night rides (N). Race your fastest time (R). A positive split means you lead." : "Finish to unlock Night. Tap the stopwatch to race your ghost. A positive split means you lead.")
                    }
                }.font(.system(size:compact ? 14 : 17,weight:.medium))
                    .frame(maxWidth:.infinity,alignment:.leading)
            default: EmptyView()
            }
        }
        .frame(maxWidth:min(size.width-112,510))
        .padding(.vertical,compact ? 10 : 26).padding(.horizontal,26)
        .background(Color.ink.opacity(0.89),in:RoundedRectangle(cornerRadius:24))
        .overlay(RoundedRectangle(cornerRadius:24).stroke(Color.pearl.opacity(0.20)))
        .frame(width:size.width,height:size.height)
        .overlay(alignment:.topTrailing) {
            if game.screen != .paused && game.screen != .logbook {
                RoundControl(symbol:"xmark",name:"Back",action:game.back).padding(12)
            }
        }
    }
    private func heading(_ s: String) -> some View {
        Text(s).font(.custom("Baskerville-SemiBold",size:34)).lineLimit(1).minimumScaleFactor(0.76)
    }
    private func setting(_ label: String, _ key: WritableKeyPath<Journal,Bool>) -> some View {
        Toggle(label,isOn:Binding(get:{ game.book[keyPath:key] },set:{ _ in game.toggle(key) }))
            .toggleStyle(.switch).tint(Color.teal).frame(maxWidth:320,minHeight:44)
    }
    private func tip(_ symbol: String, _ message: String) -> some View {
        HStack(spacing:12) {
            Image(systemName:symbol).frame(width:23).foregroundStyle(Color.gold)
            Text(message).fixedSize(horizontal:false,vertical:true)
        }
    }
    private func outfitter(_ size: CGSize) -> some View {
        let compact = size.height < 450 || size.width < 690
        let gap: CGFloat = compact ? 6 : 12
        let rows = 3
        let height = min(90,max(46,(size.height - (compact ? 158 : 237))/CGFloat(rows)))
        let start = game.gearPage * rows * 2
        return VStack(spacing:gap) {
            HStack(spacing:compact ? 10 : 15) {
                Text("Upgrade gear").font(.custom("Baskerville-SemiBold",size:compact ? 25 : 34))
                    .lineLimit(1).minimumScaleFactor(0.72)
                VStack(alignment:.leading,spacing:1) {
                    Text("\(game.book.boardName)  ·  \(game.book.boardTier+1)/5").foregroundStyle(Color.gold)
                        .font(.system(size:compact ? 14 : 16,weight:.semibold))
                    Text(game.book.boardProgress)
                        .font(.system(size:compact ? 12 : 13)).opacity(0.8)
                }.lineLimit(1).accessibilityElement(children:.combine)
                Spacer(minLength:0)
                AmberCount(count:game.book.bank)
                RoundControl(symbol:"xmark",name:"Back",action:game.back)
            }
            gearTabs(compact)
            HStack(spacing:gap) {
                ForEach(0..<2,id:\.self) { column in
                    VStack(spacing:gap) {
                        ForEach(0..<rows,id:\.self) { row in
                            gearCard(Gear.allCases[start+column*rows+row],compact:compact)
                                .frame(height:height)
                        }
                    }
                }
            }
            Text(game.hasKeyboard ? "Effects per rank    ·    A/D tabs    ·    Arrows select    ·    Enter buys    ·    Esc back" : "Effects per rank    ·    Tap a price to upgrade your board on every level.")
                .font(.system(size:compact ? 12 : 14,weight:.medium))
                .foregroundStyle(Color.pearl.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(compact ? 10 : 20)
        .frame(width:min(size.width-24,780))
        .background(Color.ink.opacity(0.94),in:RoundedRectangle(cornerRadius:24))
        .overlay(RoundedRectangle(cornerRadius:24).stroke(Color.pearl.opacity(0.22)))
        .frame(width:size.width,height:size.height)
    }

    private func gearTabs(_ compact: Bool) -> some View {
        let names = ["Board", "Handling", "Rewards"]
        return HStack(spacing:2) {
            ForEach(names.indices,id:\.self) { index in
                let active = game.gearPage == index
                Button { game.selectGearPage(index) } label: {
                    HStack(spacing:7) {
                        if game.hasKeyboard {
                            Text("\(index+1)").font(.system(size:11,weight:.semibold))
                                .frame(width:18,height:18)
                                .background((active ? Color.ink : Color.pearl).opacity(0.13),in:RoundedRectangle(cornerRadius:4))
                                .accessibilityHidden(true)
                        }
                        Text(names[index]).font(.system(size:compact ? 14 : 16,weight:.semibold))
                    }
                    .foregroundStyle(active ? Color.ink : Color.pearl)
                    .frame(maxWidth:.infinity,minHeight:44)
                    .background(active ? Color.gold : Color.clear,in:Capsule())
                    .contentShape(Capsule())
                }
                .accessibilityLabel("\(names[index]) upgrades")
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .background(Color.white.opacity(0.06),in:Capsule())
    }

    private func gearCard(_ item: Gear, compact: Bool) -> some View {
        let price = game.book.cost(item)
        let canBuy = price.map { $0 <= game.book.bank } ?? false
        let selected = game.hasKeyboard && game.selectedGear == item
        let rank = game.book.rank(item)
        let accent: Color = item.rawValue % 6 < 3 ? .gold : .aqua
        return HStack(spacing:compact ? 8 : 12) {
            Image(systemName:item.symbol).foregroundStyle(accent)
                .font(.system(size:compact ? 16 : 21,weight:.medium))
                .frame(width:compact ? 20 : 29)
            VStack(alignment:.leading,spacing:compact ? 3 : 6) {
                Text(item.name).font(.system(size:compact ? 15 : 18,weight:.bold))
                Text(item.detail).font(.system(size:compact ? 12 : 14)).opacity(0.85)
                HStack(spacing:4) {
                    ForEach(0..<4,id:\.self) { n in
                        Capsule().fill(rank > n ? accent : Color.white.opacity(0.21))
                            .frame(width:compact ? 16 : 21,height:4)
                    }
                }.accessibilityElement().accessibilityLabel("Rank \(rank) of 4")
            }.lineLimit(1).minimumScaleFactor(0.76)
            Spacer(minLength:0)
            Button { game.buy(item) } label: {
                HStack(spacing:5) {
                    Image(systemName:price == nil ? "checkmark" : "diamond.fill")
                        .font(.system(size:12))
                    Text(price.map(String.init) ?? "Max")
                }.font(.system(size:compact ? 14 : 16,weight:.bold))
                    .frame(width:compact ? 62 : 78,height:44)
                    .foregroundStyle(canBuy ? Color.ink : Color.pearl.opacity(0.7))
                    .background(canBuy ? Color.gold : Color.white.opacity(0.12),in:Capsule())
            }.disabled(!canBuy)
                .accessibilityLabel(price.map { "Upgrade \(item.name) for \($0) amber" } ?? "\(item.name) at maximum rank")
        }.padding(.horizontal,compact ? 10 : 16)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(selected ? accent.opacity(0.13) : Color.white.opacity(0.055),in:RoundedRectangle(cornerRadius:14))
            .overlay(RoundedRectangle(cornerRadius:14).stroke(selected ? accent : Color.white.opacity(0.11),
                                                              lineWidth:selected ? 1.6 : 0.7))
    }
}
