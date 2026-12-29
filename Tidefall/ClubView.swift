import SwiftUI

struct ClubView: View {
    @ObservedObject var game: Session
    let size: CGSize

    private var compact: Bool { size.height < 450 || size.width < 690 }
    private var gap: CGFloat { compact ? 6 : 12 }
    private var level: Level { game.ride.level }
    private var stamps: Int {
        Mission.allCases.filter { game.book.completed($0,on:level) }.count
    }

    var body: some View {
        let space = min(348,max(158,size.height - (compact ? 158 : 208)))
        VStack(spacing:gap) {
            header
            tabs
            if game.clubTab == 0 {
                collection.frame(height:space)
            } else {
                challenges.frame(height:space)
            }
            Text(hint)
                .font(.system(size:compact ? 12 : 14,weight:.medium))
                .foregroundStyle(Color.pearl.opacity(0.84))
                .lineLimit(1).minimumScaleFactor(0.84)
        }
        .padding(compact ? 10 : 20)
        .frame(width:min(size.width-24,780))
        .background(Color.ink.opacity(0.94),in:RoundedRectangle(cornerRadius:24))
        .overlay(RoundedRectangle(cornerRadius:24).stroke(Color.pearl.opacity(0.22)))
        .frame(width:size.width,height:size.height)
    }

    private var header: some View {
        let total = Mission.allCases.count * Level.allCases.count
        return HStack(spacing:compact ? 10 : 16) {
            Text("Surf Club")
                .font(.custom("Baskerville-SemiBold",size:compact ? 26 : 34))
                .lineLimit(1).minimumScaleFactor(0.76)
            Spacer(minLength:0)
            HStack(spacing:6) {
                Image(systemName:"seal.fill").foregroundStyle(Color.aqua)
                Text("\(game.book.stampCount)/\(total) stamps")
            }
            .font(.system(size:compact ? 14 : 16,weight:.semibold).monospacedDigit())
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("\(game.book.stampCount) of \(total) stamps earned")
            AmberCount(count:game.book.bank)
            RoundControl(symbol:"xmark",name:"Back",action:game.back)
        }
    }

    private var tabs: some View {
        HStack(spacing:2) {
            ForEach(0..<2,id:\.self) { index in
                let active = index == game.clubTab
                Button { game.clubTab = index } label: {
                    HStack(spacing:8) {
                        Image(systemName:index == 0 ? "figure.surfing" : "flag.checkered")
                        Text(index == 0 ? "Boards" : "Challenges")
                        if index == 1 {
                            Text("\(stamps)/\(Mission.allCases.count)")
                                .font(.system(size:compact ? 12 : 14,weight:.bold))
                                .padding(.horizontal,8).padding(.vertical,3)
                                .background((active ? Color.ink : Color.aqua).opacity(0.13),in:Capsule())
                        }
                    }
                    .font(.system(size:compact ? 14 : 16,weight:.semibold))
                    .foregroundStyle(active ? Color.ink : Color.pearl)
                    .frame(maxWidth:.infinity,minHeight:44)
                    .background(active ? Color.gold : Color.clear,in:Capsule())
                    .contentShape(Capsule())
                }
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .background(Color.white.opacity(0.06),in:Capsule())
    }

    private var collection: some View {
        VStack(spacing:gap) {
            HStack(spacing:gap) {
                ForEach(Legend.allCases,id:\.rawValue) { board in
                    preview(board)
                }
            }
            selection(game.selectedBoard).frame(height:compact ? 50 : 68)
        }
    }

    private func preview(_ board: Legend) -> some View {
        let selected = game.selectedBoard == board
        let equipped = game.book.legend == board
        let owned = game.book.owns(board)
        let locked = !owned && !game.book.eligible(board)
        let icon = equipped ? "checkmark.circle.fill" : owned ? "checkmark" : locked ? "lock.fill" : "diamond.fill"
        let status = equipped ? "Equipped" : owned ? "Owned" : locked ? "Locked" : board.price > 0 ? "\(board.price)" : "Earned"
        let shape = RoundedRectangle(cornerRadius:compact ? 12 : 16)
        return Button {
            game.selectedBoard = board
        } label: {
            VStack(spacing:compact ? 2 : 5) {
                DeckArt(board:board)
                    .shadow(color:.black.opacity(0.6),radius:compact ? 3 : 7,y:compact ? 2 : 5)
                    .accessibilityHidden(true)
                Text(board.name).font(.system(size:compact ? 15 : 18,weight:.bold))
                HStack(spacing:4) {
                    Image(systemName:icon).font(.system(size:compact ? 10 : 12))
                    Text(status)
                }
                .font(.system(size:compact ? 12 : 14,weight:.semibold))
                .foregroundStyle(owned ? Color.aqua : locked ? Color.pearl.opacity(0.8) : Color.gold)
            }
            .lineLimit(1).minimumScaleFactor(0.79)
            .padding(.vertical,compact ? 6 : 12)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(LinearGradient(colors:[board.tint.opacity(selected ? 0.38 : 0.19),.white.opacity(0.04)],
                                       startPoint:.top,endPoint:.bottom),in:shape)
            .overlay(shape.stroke(selected ? Color.gold : board.tint.opacity(0.38),lineWidth:selected ? 2 : 0.8))
            .contentShape(shape)
        }
        .accessibilityLabel(board.name)
        .accessibilityValue(owned || locked || board.price == 0 ? status : "\(board.price) amber")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func selection(_ board: Legend) -> some View {
        let equipped = game.book.legend == board
        let owned = game.book.owns(board)
        let gated = !owned && !game.book.eligible(board)
        let missing = board.price - game.book.bank
        let ready = !equipped && (owned || (!gated && missing <= 0))
        let action = equipped ? "Equipped" : owned ? "Equip" : gated ? board.requirement :
            missing > 0 ? "Need \(missing) more" : board.price > 0 ? "Buy & equip" : "Equip"
        return HStack(spacing:gap) {
            Image(systemName:board.symbol).foregroundStyle(board.tint)
                .font(.system(size:compact ? 17 : 22,weight:.medium)).frame(width:compact ? 26 : 34)
            VStack(alignment:.leading,spacing:2) {
                Text(board.name).font(.system(size:compact ? 15 : 19,weight:.bold))
                Text(board.detail).font(.system(size:compact ? 13 : 16)).opacity(0.9)
                    .lineLimit(2).minimumScaleFactor(0.84)
            }
            .accessibilityElement(children:.combine)
            Spacer(minLength:0)
            Button { game.chooseBoard(board) } label: {
                HStack(spacing:6) {
                    if !owned && !gated && board.price > 0 {
                        Image(systemName:"diamond.fill").font(.system(size:12))
                        if ready { Text("\(board.price)") }
                    } else if equipped || gated {
                        Image(systemName:equipped ? "checkmark" : "lock.fill")
                    }
                    Text(action)
                }
                .font(.system(size:compact ? 14 : 16,weight:.bold))
                .lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal,8)
                .frame(width:compact ? 162 : 194,height:compact ? 44 : 50)
                .foregroundStyle(ready ? Color.ink : equipped ? Color.aqua : Color.pearl)
                .background(ready ? Color.gold : Color.white.opacity(0.1),in:Capsule())
            }.disabled(!ready)
                .accessibilityLabel(ready && !owned && board.price > 0 ? "Buy and equip \(board.name) for \(board.price) amber" : action)
        }.padding(.horizontal,compact ? 4 : 10)
    }

    private var challenges: some View {
        VStack(spacing:gap) {
            HStack(spacing:8) {
                Image(systemName:level.symbol).foregroundStyle(Color.aqua)
                Text("\(level.rawValue)  ·  \(level.title)")
                Spacer(minLength:0)
                Text(game.book.stampCount < 12 ? "\(12-game.book.stampCount) more stamps for Eclipse" : "Eclipse unlocked")
                    .foregroundStyle(Color.gold).font(.system(size:compact ? 13 : 16,weight:.medium))
            }
            .font(.system(size:compact ? 15 : 20,weight:.bold))
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal,compact ? 8 : 16)
            ForEach(Mission.allCases,id:\.rawValue) { mission in
                challenge(mission)
            }
        }
    }

    private func challenge(_ mission: Mission) -> some View {
        let done = game.book.completed(mission,on:level)
        return HStack(spacing:compact ? 8 : 12) {
            Image(systemName:mission.symbol).font(.system(size:compact ? 18 : 24))
                .frame(width:compact ? 24 : 32).foregroundStyle(done ? Color.aqua : Color.gold)
            VStack(alignment:.leading,spacing:compact ? 1 : 4) {
                Text(mission.name).font(.system(size:compact ? 15 : 18,weight:.bold))
                Text(mission.detail).font(.system(size:compact ? 13 : 15)).opacity(0.85)
            }.lineLimit(1).minimumScaleFactor(0.82)
            Spacer(minLength:0)
            HStack(spacing:5) {
                Image(systemName:done ? "checkmark.seal.fill" : "diamond.fill")
                Text(done ? "Earned" : "+\(mission.bonus)")
            }
            .font(.system(size:compact ? 14 : 16,weight:.semibold))
            .foregroundStyle(done ? Color.aqua : Color.gold)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(done ? "Stamp earned" : "Earn a stamp and \(mission.bonus) amber")
        }
        .padding(.horizontal,compact ? 10 : 16)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(done ? Color.aqua.opacity(0.1) : Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12))
    }

    private var hint: String {
        if game.clubTab == 1 {
            return game.hasKeyboard ? "Finish a course to unlock N for night and R to race your fastest ghost.    ·    A/D tabs" :
                "Finish a course to unlock Night and race your fastest ghost at the harbor."
        }
        return game.hasKeyboard ? "A/D tabs    ·    Arrows select    ·    Enter buys or equips    ·    Esc back" :
            "Tap a board to preview it. Your upgrades carry over to every board."
    }
}

private extension Legend {
    var tint: Color {
        switch self {
        case .classic: return Color(red:0.96,green:0.69,blue:0.39)
        case .surge: return .aqua
        case .kestrel: return Color(red:1,green:0.48,blue:0.36)
        case .lantern: return .gold
        case .eclipse: return Color(red:0.76,green:0.63,blue:1)
        }
    }

    var rail: Color {
        switch self {
        case .classic: return Color(red:0.44,green:0.20,blue:0.08)
        case .surge: return Color(red:0.03,green:0.29,blue:0.39)
        case .kestrel: return Color(red:0.51,green:0.10,blue:0.14)
        case .lantern: return Color(red:0.76,green:0.27,blue:0.04)
        case .eclipse: return Color(red:0.17,green:0.08,blue:0.35)
        }
    }
}

private struct DeckArt: View {
    let board: Legend

    var body: some View {
        Canvas { ctx, size in
            let angle = min(1.08,atan2(size.width,size.height) * 0.86)
            let scale = min(size.width / (166*sin(angle)+34*cos(angle)),
                            size.height / (166*cos(angle)+34*sin(angle)))
            ctx.translateBy(x:size.width/2,y:size.height/2)
            ctx.rotate(by:.radians(Double(angle)))
            ctx.scaleBy(x:scale,y:scale)

            let hull = outline
            ctx.drawLayer { deck in
                deck.clip(to:hull)
                deck.fill(hull,with:.linearGradient(Gradient(colors:[board.rail,board.tint,board.tint,board.rail]),
                                                    startPoint:CGPoint(x:-24,y:0),endPoint:CGPoint(x:24,y:0)))
                decorate(&deck)
                deck.fill(hull,with:.linearGradient(Gradient(colors:[.white.opacity(0.34),.clear,.black.opacity(0.2)]),
                                                    startPoint:CGPoint(x:-13,y:-32),endPoint:CGPoint(x:19,y:15)))
            }
            ctx.stroke(hull,with:.color(.pearl.opacity(0.9)),lineWidth:1.5)
            let seal = Path(ellipseIn:CGRect(x:-15,y:-32,width:30,height:30))
            ctx.fill(seal,with:.color(.ink))
            ctx.stroke(seal,with:.color(.pearl),lineWidth:1.3)
            let icon = Text(Image(systemName:board.symbol)).font(.system(size:15,weight:.bold)).foregroundColor(board.tint)
            ctx.draw(icon,at:CGPoint(x:0,y:-17))
        }
    }

    private var outline: Path {
        let nose: CGFloat = board == .classic || board == .lantern ? 17 : 5
        var path = Path()
        path.move(to:CGPoint(x:0,y:-82))
        path.addCurve(to:CGPoint(x:15,y:68),control1:CGPoint(x:nose,y:-78),control2:CGPoint(x:30,y:-23))
        switch board {
        case .classic, .lantern:
            path.addCurve(to:CGPoint(x:-15,y:68),control1:CGPoint(x:12,y:86),control2:CGPoint(x:-12,y:86))
        case .surge, .kestrel:
            path.addLine(to:CGPoint(x:14,y:80))
            path.addLine(to:CGPoint(x:0,y:board == .kestrel ? 60 : 70))
            path.addLine(to:CGPoint(x:-14,y:80))
            path.addLine(to:CGPoint(x:-15,y:68))
        case .eclipse:
            path.addLine(to:CGPoint(x:0,y:82))
            path.addLine(to:CGPoint(x:-15,y:68))
        }
        path.addCurve(to:CGPoint(x:0,y:-82),control1:CGPoint(x:-30,y:-23),control2:CGPoint(x:-nose,y:-78))
        path.closeSubpath()
        return path
    }

    private func decorate(_ ctx: inout GraphicsContext) {
        switch board {
        case .classic:
            for x: CGFloat in [-14,-10,-7,0,7,10,14] {
                let width: CGFloat = x == 0 ? 5 : 1.5
                let stripe = Path(CGRect(x:x-width/2,y:-82,width:width,height:164))
                ctx.fill(stripe,with:.color(x == 0 ? .pearl : board.rail))
            }
        case .surge:
            for y: CGFloat in [16,38,60] {
                var wave = Path()
                wave.move(to:CGPoint(x:-24,y:y+5))
                wave.addCurve(to:CGPoint(x:24,y:y-10),control1:CGPoint(x:-3,y:y-24),control2:CGPoint(x:7,y:y+9))
                ctx.stroke(wave,with:.color(.pearl),lineWidth:12)
                ctx.stroke(wave,with:.color(board.rail),lineWidth:7)
            }
        case .kestrel:
            for y: CGFloat in [-53,14,32,50] {
                var wing = Path()
                wing.move(to:CGPoint(x:-24,y:y+16))
                wing.addLine(to:CGPoint(x:0,y:y-5))
                wing.addLine(to:CGPoint(x:24,y:y+16))
                ctx.stroke(wing,with:.color(.ink),lineWidth:10)
                ctx.stroke(wing,with:.color(.pearl),lineWidth:4)
            }
        case .lantern:
            for i in 0..<16 {
                let angle = CGFloat(i) * .pi / 8
                var ray = Path()
                ray.move(to:CGPoint(x:0,y:24))
                ray.addLine(to:CGPoint(x:110*cos(angle),y:24+110*sin(angle)))
                ctx.stroke(ray,with:.color(board.rail),lineWidth:3)
            }
            ctx.fill(Path(ellipseIn:CGRect(x:-11,y:13,width:22,height:22)),with:.color(.pearl))
        case .eclipse:
            for radius: CGFloat in [10,17,24,32,42,54] {
                let orbit = Path(ellipseIn:CGRect(x:-radius,y:29-radius,width:2*radius,height:2*radius))
                ctx.stroke(orbit,with:.color(board.rail),lineWidth:3)
            }
            ctx.fill(Path(ellipseIn:CGRect(x:-10,y:19,width:20,height:20)),with:.color(.pearl))
            ctx.fill(Path(ellipseIn:CGRect(x:-6,y:16,width:20,height:20)),with:.color(.ink))
        }
    }
}
