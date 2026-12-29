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

private struct RoundControl: View {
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

private struct AmberCount: View {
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
    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            Seascape(ride:game.ride,clock:game.clock,title:game.isTitle,tension:game.tension,still:reduced,live:live)
                .ignoresSafeArea()
            if game.screen == .harbor || game.screen == .drawing {
                LinearGradient(stops:[.init(color:.black.opacity(0.57),location:0),
                                      .init(color:.black.opacity(0.29),location:0.29),
                                      .init(color:.clear,location:0.54)],startPoint:.leading,endPoint:.trailing)
                    .ignoresSafeArea().allowsHitTesting(false)
            } else if game.screen != .riding {
                Color.ink.opacity(0.68).ignoresSafeArea()
            }
            GeometryReader { frame in
                let size = frame.size
                switch game.screen {
                case .harbor,.drawing: harbor(size)
                case .riding: gauges(size)
                default: panel(size)
                }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.pearl)
        .preferredColorScheme(.dark)
    }

    private func harbor(_ size: CGSize) -> some View {
        let unit = min(size.width*0.38, size.height*0.83, 490)
        let pad = max(12.0,min(32,size.height*0.043))
        return ZStack {
            HStack(spacing:10) {
                AmberCount(count:game.book.bank)
                Spacer()
                RoundControl(symbol:"questionmark",name:"How to ride") { game.show(.guide) }
                RoundControl(symbol:"gearshape",name:"Settings") { game.show(.settings) }
            }.padding(pad).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topTrailing)
                .opacity(game.screen == .drawing ? 0 : 1)
                .allowsHitTesting(game.screen != .drawing)
            VStack(spacing:0) {
                if game.ride.level == .ice {
                    Image(systemName:"snowflake").font(.system(size:unit*0.12,weight:.light))
                        .foregroundStyle(Color.aqua).frame(height:unit*0.137)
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
                    Text(game.ride.level.title.uppercased()).font(.system(size:max(10,unit*0.035),weight:.semibold))
                        .tracking(unit*0.012).fixedSize()
                    Rectangle().frame(height:0.7)
                }.foregroundStyle(game.ride.level == .ice ? Color.aqua : Color.gold)
                    .frame(width:unit*0.88).shadow(color:.black,radius:3)
                Spacer().frame(height:min(64, size.height*0.115))
                LaunchPad(game:game,compact:unit < 285).frame(width:max(185,unit*0.80))
                if game.screen != .drawing {
                    Button { game.show(.outfitter) } label: {
                        Label("Upgrade gear",systemImage:"arrow.up.circle")
                            .font(.system(size:15,weight:.medium))
                            .frame(minWidth:148,minHeight:44).contentShape(Rectangle())
                    }.shadow(radius:4).padding(.top,7)
                } else { Color.clear.frame(height:51) }
            }
            .frame(width:unit)
            .position(x:size.width*0.233+pad*0.3,y:size.height*0.516)
            if game.screen == .harbor {
                VStack(alignment:.trailing,spacing:9) {
                    let best = game.best(for:game.ride.level)
                    if best > 0 {
                        Label("Best  \(best) m",systemImage:"flag.checkered")
                            .font(.system(size:14,weight:.medium)).shadow(color:.black,radius:4)
                            .padding(.trailing,10)
                    }
                    levelPicker
                }.padding(pad).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomTrailing)
            }
        }
        .frame(width:size.width,height:size.height)
    }

    private var levelPicker: some View {
        HStack(spacing:0) {
            ForEach(Level.allCases,id:\.rawValue) { level in
                let selected = game.ride.level == level
                let tint = level == .ice ? Color.aqua : Color.gold
                Button { game.select(level) } label: {
                    HStack(spacing:6) {
                        Image(systemName:level == .ice ? "snowflake" : "water.waves")
                        Text("Level \(level.rawValue)")
                    }
                    .font(.system(size:14,weight:.semibold))
                    .frame(width:94,height:44).contentShape(Capsule())
                    .foregroundStyle(selected ? Color.ink : Color.pearl)
                    .background(selected ? tint : Color.clear,in:Capsule())
                }
                .accessibilityLabel("Level \(level.rawValue), \(level.title)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(3).background(Color.ink.opacity(0.84),in:Capsule())
            .overlay(Capsule().stroke(Color.pearl.opacity(0.45),lineWidth:0.8))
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
                    if ride.chain > 0 {
                        Text("Current ×\(ride.chain)").font(.system(size:17,weight:.semibold))
                            .foregroundStyle(Color.aqua).shadow(color:.black,radius:3)
                    }
                }
            }.padding(pad).allowsHitTesting(false)
                .overlay(alignment:.topTrailing) {
                    // Reserve only the pause target. The rest of the HUD passes drags to the board.
                    RoundControl(symbol:"pause.fill",name:"Pause",action:game.pause).padding(pad)
                }
            if let hint = rideHint(ride) {
                Text(hint)
                    .foregroundStyle(ride.jumpWindow ? Color.gold : (ride.clearance > 0 ? .aqua : .pearl))
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .font(.system(size:14,weight:.semibold))
                    .padding(.vertical,9).padding(.horizontal,16).background(Color.ink.opacity(0.73),in:Capsule())
                    .frame(maxWidth:max(150, size.width - 320))
                    .position(x:size.width/2,y:pad+22).allowsHitTesting(false)
            }
        }.frame(width:size.width,height:size.height)
    }

    private func rideHint(_ ride: Voyage) -> String? {
        let ice = ride.level == .ice
        if ride.impact > 0 { return ice ? "Ice hit · Speed lost" : "Reef hit · Speed lost" }
        if ride.jumpWindow {
            let hazard = ride.shelfAhead ? "Ice shelf" : (ice ? "Ice floe" : "Reef")
            return game.hasKeyboard ? "\(hazard)  ·  Press Space" : "\(hazard)  ·  Tap to jump"
        }
        if ride.clearance > 0 {
            if ride.clearedShelf { return "Shelf cleared  ·  +\(Voyage.shelfBonus) amber" }
            return ice ? "Ice floe cleared" : "Reef cleared"
        }
        if let metres = ride.shelfWarning { return "Ice shelf in \(metres) m" }
        if ride.time < 5.5 {
            return game.hasKeyboard ? "← → or A/D   ·   Space jumps   ·   Esc pauses" : "Drag to steer    ·    Tap to jump"
        }
        return nil
    }

    private func panel(_ size: CGSize) -> some View {
        let compact = size.height < 395
        return VStack(spacing:compact ? 9 : 16) {
            switch game.screen {
            case .logbook:
                heading(game.ride.arrived ? (game.canAdvance ? "Coast crossed" : "Ice Passage crossed") : (game.newRecord ? "Personal best" : "Ride complete"))
                Text("\(Int(game.ride.distance)) m").font(.system(size:compact ? 46 : 62,weight:.medium,design:.serif))
                HStack(spacing:22) {
                    Label("+\(game.ride.haul) amber",systemImage:"diamond.fill").foregroundStyle(Color.gold)
                    Text("Best chain  ×\(game.ride.longest)")
                }.font(.system(size:16,weight:.medium))
                if game.canAdvance {
                    Text("Next  ·  The Ice Passage").foregroundStyle(Color.aqua)
                } else if game.ride.level == .ice {
                    Text("Ice shelves cleared  \(game.ride.shelvesCleared)/3").foregroundStyle(Color.aqua)
                }
                HStack(spacing:14) {
                    if game.canAdvance {
                        Button(action:game.harbor) { Text("Ride again").frame(maxWidth:.infinity,minHeight:50) }
                    } else {
                        Button { game.show(.outfitter) } label: { Text("Upgrade gear").frame(maxWidth:.infinity,minHeight:50) }
                    }
                    Button(action:game.continueRide) {
                        GoldButton(text:(game.canAdvance ? "Level 2" : "Ride again") + (game.hasKeyboard ? "  ↵" : ""),
                                   symbol:game.canAdvance ? "snowflake" : "arrow.clockwise")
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
                heading("How to ride")
                VStack(alignment:.leading,spacing:compact ? 9 : 17) {
                    tip("play.fill", game.hasKeyboard ? "Hold Space. Release when the bar turns green." : "Hold to charge. Release when the bar turns green.")
                    tip("arrow.left.and.right", game.hasKeyboard ? "Steer with ← and → or A and D. Esc or P pauses." : "Drag sideways to steer. Lift to hold your line.")
                    tip("diamond.fill","Collect amber to upgrade your gear.")
                    tip("chevron.up.2","Ride over turquoise currents to keep speed.")
                    if game.ride.level == .ice {
                        tip("snowflake",game.hasKeyboard ? "Jump shelves with Space, ↑ or W for \(Voyage.shelfBonus) amber." : "Tap or swipe up to jump shelves for \(Voyage.shelfBonus) amber.")
                    } else {
                        tip("arrow.up", game.hasKeyboard ? "Jump reefs with Space, ↑ or W. Reach 1,500 m." : "Tap or swipe up to clear reefs. Reach 1,500 m.")
                    }
                }.font(.system(size:compact ? 15 : 17,weight:.medium))
            case .outfitter:
                HStack(spacing:20) {
                    heading("Upgrade gear")
                    AmberCount(count:game.book.bank)
                }
                ForEach(Gear.allCases, id:\.rawValue) { item in row(item) }
            default: EmptyView()
            }
        }
        .frame(maxWidth:min(size.width-112,510))
        .padding(.vertical,compact ? 14 : 30).padding(.horizontal,26)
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
        Text(s).font(.custom("Baskerville-SemiBold",size:34))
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
    private func row(_ item: Gear) -> some View {
        let price = game.book.cost(item)
        let canBuy = price.map { $0 <= game.book.bank } ?? false
        return HStack(spacing:12) {
            Image(systemName:item.symbol).foregroundStyle(Color.gold).frame(width:26)
            VStack(alignment:.leading,spacing:4) {
                HStack {
                    Text(item.name).font(.system(size:17,weight:.bold))
                    HStack(spacing:4) {
                        ForEach(0..<4,id:\.self) { n in
                            Capsule().fill(game.book.rig[item.rawValue]>n ? Color.gold : Color.white.opacity(0.27))
                                .frame(width:14,height:5)
                        }
                    }
                }
                Text(item.detail).font(.system(size:14)).opacity(0.8)
            }
            Spacer()
            Button { game.buy(item) } label: {
                Label(price.map(String.init) ?? "Max",systemImage:price == nil ? "checkmark" : "diamond.fill")
                    .font(.system(size:16,weight:.bold)).frame(width:96,height:44)
                    .foregroundStyle(canBuy ? Color.ink : Color.pearl.opacity(0.67))
                    .background(canBuy ? Color.gold : Color.white.opacity(0.14),in:Capsule())
            }.disabled(!canBuy).accessibilityLabel("Upgrade \(item.name) for \(price ?? 0) amber")
        }.frame(minHeight:52)
    }
}
