import CoreGraphics
import Foundation

extension Camera {
    // Each key pose has its own foot placement. Register the tail with the
    // projected line of the board, keeping the hit position stable on screen.
    private enum Pose: Int {
        case edge, carve, compress, extend, tuck, slip, thrown, tumble, deck

        var anchor: (x:Double,y:Double,scale:Double) {
            switch self {
            case .edge: return (192,403,1.04)
            case .carve: return (184,398,0.98)
            case .compress: return (206,396,1)
            case .extend: return (212,411,1.13)
            case .tuck: return (193,381,1.12)
            case .slip: return (242,410,1.17)
            case .thrown: return (211,184,1.10)
            case .tumble: return (208,202,1.02)
            case .deck: return (208,216,0.68)
            }
        }

        // Three points on the exposed rail of each board in atlas pixels.
        var rail: [CGPoint] {
            switch self {
            case .edge: return [CGPoint(x:122,y:375),CGPoint(x:209,y:428),CGPoint(x:273,y:319)]
            case .carve: return [CGPoint(x:61,y:356),CGPoint(x:133,y:440),CGPoint(x:296,y:328)]
            case .compress: return [CGPoint(x:128,y:358),CGPoint(x:198,y:418),CGPoint(x:280,y:357)]
            case .extend: return [CGPoint(x:157,y:369),CGPoint(x:199,y:440),CGPoint(x:275,y:370)]
            case .tuck: return [CGPoint(x:115,y:357),CGPoint(x:151,y:432),CGPoint(x:320,y:261)]
            case .slip: return [CGPoint(x:172,y:394),CGPoint(x:222,y:443),CGPoint(x:347,y:305)]
            case .deck: return [CGPoint(x:109,y:310),CGPoint(x:214,y:472),CGPoint(x:303,y:309)]
            case .thrown, .tumble: return []
            }
        }
    }

    private func pose(_ c: CGContext, _ p: Pose, _ size: Double) {
        let a = p.anchor, scale = size*a.scale/418
        c.saveGState()
        defer { c.restoreGState() }
        c.scaleBy(x:scale,y:scale)
        c.translateBy(x:-a.x,y:-a.y)
        c.place(art.carves[p.rawValue],0,0,418,418)
        guard boardTier > 0 || run.board != .classic else { return }
        let rail = p.rail
        guard rail.count == 3 else { return }
        let (r,g,b) = finishTint
        c.setLineCap(.round)
        c.setLineWidth(7)
        c.setStrokeColor(red:r,green:g,blue:b,alpha:0.97)
        c.move(to:rail[0])
        c.addQuadCurve(to:rail[2],control:rail[1])
        c.strokePath()
    }

    func ridingPose(_ c: CGContext, _ size: Double) {
        let turn = title ? 0 : run.carve
        let weight = abs(turn)
        let lean = quiet ? 0 : turn*0.14 + sin(time*2)*0.016
        c.rotate(by:lean)
        if title {
            board(c,size)
        } else if let move = run.trick {
            aerial(c,move,size)
        } else if run.jumping || run.altitude > 0 || run.vertical > 0 {
            // Extension, knee tuck at the apex, then level the rail on descent.
            if turn < -0.1 { c.scaleBy(x:-1,y:1) }
            if run.vertical > 4.2 {
                c.rotate(by:-0.018*run.vertical)
                pose(c,.extend,size)
            } else if run.vertical > -3.6 {
                c.rotate(by:-0.14-0.05*run.vertical)
                pose(c,.tuck,size)
            } else {
                c.rotate(by:0.07)
                board(c,size)
            }
        } else if run.splash > 0.27 {
            pose(c,.compress,size)
        } else if weight > 0.15 {
            if turn < 0 { c.scaleBy(x:-1,y:1) }
            if weight > 0.76 {
                c.rotate(by:(weight-1)*0.36)
                pose(c,.carve,size)
            } else {
                c.rotate(by:(weight-0.55)*0.44)
                pose(c,.edge,size)
            }
        } else {
            board(c,size)
        }
    }

    func wipeout(_ c: CGContext, _ x: Double, _ water: Double, _ size: Double) {
        let t = quiet ? Voyage.crashDuration : run.crashTime
        let velocity = min(1,run.impactSpeed/38)
        let side = abs(run.carve) > 0.15 ? (run.carve < 0 ? -1.0 : 1.0) : (run.x > 0 ? -1.0 : 1.0)
        let lift = run.altitude*jumpScale/size
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x:x,y:water)
        c.scaleBy(x:size*side,y:size)
        if t < 0.12 {
            c.translateBy(x:0,y:-lift)
            c.rotate(by:t*1.8)
            pose(c,.slip,1)
            return
        }
        let elapsed = t-0.12
        let flight = 0.54+velocity*0.14+lift*0.11
        let a = elapsed/flight
        let distance = 0.53+velocity*0.46
        let deckTime = min(1,elapsed/(0.49+lift*0.1))
        let boardX = -0.72*(1-pow(1-deckTime,2))
        let boardY = -(lift+0.26)*(1-deckTime)-1.48*deckTime*(1-deckTime)
        c.saveGState()
        c.clip(to:CGRect(x:-2,y:-4,width:4,height:4.03))
        c.translateBy(x:boardX,y:boardY-0.06)
        c.rotate(by:0.31-1.82*deckTime)
        pose(c,.deck,1)
        c.restoreGState()

        // The rider's centre of mass and board have independent trajectories.
        // Submerge the figure at the surface instead of fading it out midair.
        if a < 1.2 {
            c.saveGState()
            c.clip(to:CGRect(x:-2,y:-4,width:4,height:4))
            c.translateBy(x:a*distance,y:-(0.61+lift)*(1-a)-(2.05+velocity)*a*(1-a))
            c.rotate(by:a*2.4-0.24)
            pose(c,a < 0.52 ? .thrown : .tumble,1-0.22*a)
            c.restoreGState()
        }
        if !quiet {
            splash(c,x:boardX,age:(deckTime-0.78)*1.7+max(0,elapsed-0.49),power:0.46)
            splash(c,x:distance,age:(a-0.87)*1.7,power:1.0)
        }
    }

    private func splash(_ c: CGContext, x: Double, age: Double, power: Double) {
        guard age > 0 && age < 1 else { return }
        let reach = (0.22+age)*power
        c.setStrokeColor(red:0.83,green:0.98,blue:1,alpha:1-age)
        c.setLineWidth(0.012)
        c.strokeEllipse(in:CGRect(x:x-reach,y:-reach*0.18,width:2*reach,height:reach*0.36))
        for i in 0..<230 {
            let n = Double(i)
            let p = age*(1+0.4*sin(n*1.7))
            guard p < 1 else { continue }
            let px = x+(0.15+p*1.38)*sin(n*7)*power
            let py = 0.07*cos(n*9)-power*4*p*(1-p)*(0.5+0.46*sin(n*3))
            let r = power*(0.03+0.024*cos(n*5))*(1-p)
            c.color(0.63,0.89,1,0.54*(1-p))
            c.oval(px,py,1.6*r,2*r)
            c.color(1,1,1,1-p)
            c.oval(px,py-r,r*0.66,r)
        }
    }
}
