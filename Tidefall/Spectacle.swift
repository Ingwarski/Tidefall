import CoreGraphics
import Foundation

extension Camera {
    var boardTint: (Double,Double,Double) {
        switch run.board {
        case .classic: return (1,0.77,0.35)
        case .surge: return (0.07,1,0.87)
        case .kestrel: return (1,0.36,0.19)
        case .lantern: return (1,0.78,0.11)
        case .eclipse: return (0.81,0.47,1)
        }
    }

    func insignia(_ c: CGContext) {
        let (r,g,b) = boardTint
        c.color(0.015,0.06,0.09,0.92)
        c.oval(225,404,32,30)
        c.color(r,g,b,1)
        switch run.board {
        case .surge:
            c.polygon([CGPoint(x:231,y:378),CGPoint(x:205,y:407),CGPoint(x:223,y:407),
                       CGPoint(x:217,y:430),CGPoint(x:245,y:397),CGPoint(x:227,y:397)])
        case .lantern:
            c.polygon([CGPoint(x:225,y:378),CGPoint(x:245,y:404),CGPoint(x:225,y:430),CGPoint(x:205,y:404)])
            c.color(1,1,0.86,1)
            c.oval(225,404,5,9)
        case .kestrel:
            for s in [-1.0,1.0] {
                c.polygon([CGPoint(x:225,y:408),CGPoint(x:225+s*29,y:390),
                           CGPoint(x:225+s*16,y:410),CGPoint(x:225,y:421)])
            }
        case .eclipse:
            c.oval(225,404,23,23)
            c.color(0.05,0.07,0.16,1)
            c.oval(232,398,17,17)
        case .classic: break
        }
    }

    func boardTrail(_ c: CGContext, _ x: Double, _ y: Double, _ size: Double) {
        let (r,g,b) = boardTint
        c.saveGState()
        c.setBlendMode(.screen)
        c.color(r,g,b,0.24)
        c.oval(x,y,size*0.23,size*0.031)
        for i in 0..<48 {
            let k = Double(i)
            let z = (k/48 + (quiet ? 0 : time*1.9)).truncatingRemainder(dividingBy:1)
            let side = i.isMultiple(of:2) ? -1.0 : 1.0
            let dx = side*size*(0.12 + z*(0.32 + 0.19*cos(k*14.4)))
            let length = size*(0.016 + z*0.034)
            c.color(r,g,b,(1-z)*(run.burstTime > 0 ? 1 : 0.74))
            c.oval(x+dx,y+size*z*0.79,length,length*0.31)
        }
        c.restoreGState()
    }

    // The physics integration supplies both the board's flight and takeoff time.
    // Change poses as the rider turns, keeping the axis through the hips.
    func aerial(_ c: CGContext, _ move: Trick, _ size: Double) {
        let p = run.trickProgress
        guard p >= 0.04, p <= 0.96 else {
            c.place(art.rider,-size/2,-size,size,size)
            return
        }
        c.translateBy(x:0,y:-size*0.48)
        var pose = 0
        let t = (p-0.04)/0.92
        switch move {
        case .grab:
            c.rotate(by:0.32*sin(t * .pi))
        case .flip:
            pose = 3
            c.rotate(by:2 * .pi * t)
        case .spin:
            let step = Int((4*t).rounded())
            pose = [0,1,2,1,0][step]
            if step == 3 { c.scaleBy(x:-1,y:1) }
            c.rotate(by:0.18*sin(t*2 * .pi))
        }
        if !quiet {
            let (r,g,b) = boardTint
            for i in 0..<3 {
                let start = t*5 + Double(i)*2.09
                c.setStrokeColor(red:r,green:g,blue:b,alpha:0.75*sin(t * .pi))
                c.setLineWidth(size*0.012)
                c.addArc(center:.zero,radius:size*0.55,startAngle:start,endAngle:start+1.2,clockwise:false)
                c.strokePath()
            }
        }
        c.place(art.aerials[pose],-size/2,-size/2,size,size)
    }

    func echo(_ c: CGContext, _ pose: GhostPose) {
        let depth = pose.distance-run.distance
        guard depth > -2.6, depth < 65 else { return }
        let p = project(pose.x,depth)
        let ratio = 9.6/(9.6+depth)
        let size = h*0.245*ratio
        let y = p.y - pose.altitude*jumpScale*ratio
        c.saveGState()
        c.setAlpha(min(0.65,(depth+2.6)*0.35,(65-depth)/20))
        c.setShadow(offset:.zero,blur:size*0.095,color:CGColor(red:0.2,green:1,blue:1,alpha:1))
        c.setBlendMode(.screen)
        c.place(art.ghost,p.x-size/2,y-size,size,size)
        c.color(0.34,1,1,0.98)
        c.oval(p.x,p.y,size*0.23,size*0.026)
        let d = size*0.052
        c.polygon([CGPoint(x:p.x-d,y:y-size-2*d),CGPoint(x:p.x+d,y:y-size-2*d),CGPoint(x:p.x,y:y-size-d)])
        c.restoreGState()
    }

    func chase(_ c: CGContext) {
        let threat = run.peril.danger
        let scale = h*(0.32+0.32*threat)
        let side = run.level.rawValue.isMultiple(of:2) ? -1.0 : 1.0
        let ripple = quiet ? 0 : sin(time*4)
        let x = project(run.x,0).x + side*h*(0.42-0.32*threat + 0.03*ripple)
        let y = h*(1.04 + 0.12*(1-run.eventIntensity) + 0.013*ripple)
        c.saveGState()
        c.setAlpha(run.crash == .caught ? 1 : min(1,run.eventIntensity*1.8))
        c.translateBy(x:x,y:y)
        c.rotate(by:-side*0.09)
        c.place(art.hazards[0],-scale/2,-scale,scale,scale)
        c.restoreGState()
    }

    // Repeated rock arches recede towards the far opening. The tunnel and
    // crystal share the same world-space course as all ordinary obstacles.
    func grotto(_ c: CGContext) {
        let cave = run.passage
        let (r,g,b) = cave.tint
        let fade = min(1,(run.distance-cave.entry)/5,(cave.exit-run.distance)/8)
        c.saveGState()
        c.color(r*0.12,g*0.07,b*0.12,0.66*fade)
        c.fill(CGRect(x:0,y:0,width:w,height:h))
        c.setAlpha(fade)
        for i in (0...8).reversed() {
            let z = cave.entry + 10*Double(i)
            let ahead = z-run.distance
            guard ahead > -5 && ahead < 68 else { continue }
            let anchor = project(cave.center(at:z),ahead)
            let size = zoom*24/(9.6+ahead)
            c.place(art.hazards[1],anchor.x-size/2,anchor.y-size*0.96,size,size)
        }
        // Shafts of cave light graze the walls, leaving the route readable.
        c.setBlendMode(.screen)
        for edge in [0.0,w] {
            let colors = [CGColor(red:r,green:g,blue:b,alpha:0.32),CGColor(red:r,green:g,blue:b,alpha:0)]
            if let glow = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors as CFArray,locations:nil) {
                let source = CGPoint(x:edge,y:h*0.5)
                c.drawRadialGradient(glow,startCenter:source,startRadius:0,endCenter:source,endRadius:w*0.46,options:[])
            }
        }
        c.restoreGState()
        for i in 0..<72 {
            let n = Double(i)
            let t = n*13.34-run.distance
            let depth = t-floor(t/44)*44
            let s = zoom/(9.6+depth)
            let side = i.isMultiple(of:2) ? 1.0 : -1.0
            let loc = project(cave.center(at:run.distance+depth)+side*(5+2*sin(n)),depth)
            let light = 0.55+0.34*sin(n*8+time*3.4)
            c.color(r,g,b,light*fade)
            c.oval(loc.x,loc.y-s*(2.7+2.5*cos(21*n)),0.047*s,0.07*s)
        }
    }

    func treasureTrail(_ c: CGContext) {
        c.saveGState()
        defer { c.restoreGState() }
        let cave = run.passage
        let (r,g,b) = cave.tint
        if run.caveVisible {
            let depth = cave.entry-run.distance
            let p = project(cave.mouth,depth)
            let s = zoom/(9.6+depth)
            let width = run.caveRadius*4.1*s
            c.place(art.hazards[1],p.x-width/2,p.y-width*0.96,width,width)
            c.color(r,g,b,0.66)
            c.oval(p.x,p.y,run.caveRadius*s,s*0.29)
        } else if run.underground && run.distance < cave.gem {
            let depth = cave.gem-run.distance
            let p = project(cave.crystal,depth)
            let s = zoom/(9.6+depth)
            c.translateBy(x:p.x,y:p.y-s*(1.24+0.15*sin(time*4)))
            c.scaleBy(x:s,y:s)
            c.setShadow(offset:.zero,blur:s*0.68,color:CGColor(red:r,green:g,blue:b,alpha:1))
            c.color(r,g,b,1)
            c.polygon([CGPoint(x:0,y:-1),CGPoint(x:0.54,y:-0.15),CGPoint(x:0,y:1),CGPoint(x:-0.54,y:-0.15)])
            c.color(0.9,1,1,1)
            c.polygon([CGPoint(x:0,y:-1),CGPoint(x:0.54,y:-0.15),CGPoint(x:0,y:0)])
            c.color(r*0.72,g*0.44,b*0.91,1)
            c.polygon([CGPoint(x:0,y:0),CGPoint(x:0.54,y:-0.15),CGPoint(x:0,y:1)])
        }
    }
}
