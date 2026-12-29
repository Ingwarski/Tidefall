import Foundation
import CoreGraphics

extension Camera {
    // Painted behind all of the obstacles, trails and animals. A large wall
    // can roll into either side of the frame without covering the next jump.
    func disaster(_ c: CGContext, wave: CGImage, ice: CGImage, volcano: CGImage? = nil) {
        let strength = run.eventIntensity
        guard !title, strength > 0, w > 0, h > 0 else { return }
        c.saveGState()
        defer { c.restoreGState() }
        switch run.event {
        case .tsunami, .glacier:
            let frozen = run.event == .glacier
            let wall = frozen ? ice : wave
            breakingWall(c, wall, frozen: frozen, right: false, power: strength)
            breakingWall(c, wall, frozen: frozen, right: true, power: strength)
        case .eruption:
            eruption(c, volcano, strength)
        case .shark, .none:
            break
        }
    }

    // The atlas contains a little photographed water along the lower and
    // leading edges. Feather those edges into the live surface. In a Quartz
    // image mask black is opaque and white cuts the underlying image away.
    private static let wallMask: CGImage = {
        let size = 96
        var samples = [UInt8]()
        for row in 0..<size {
            let y = Double(row)/Double(size-1)
            for col in 0..<size {
                let x = Double(col)/Double(size-1)
                let t = max(0,(x-0.81)/0.19,(y-0.84)/0.16)
                let fade = min(1,t)
                samples.append(UInt8(255*fade*fade*(3-2*fade)))
            }
        }
        let data = CGDataProvider(data:Data(samples) as CFData)!
        return CGImage(maskWidth:size,height:size,bitsPerComponent:8,bitsPerPixel:8,
                       bytesPerRow:size,provider:data,decode:nil,shouldInterpolate:true)!
    }()

    private func breakingWall(_ c: CGContext, _ image: CGImage, frozen: Bool, right: Bool, power: Double) {
        // The far bank crests a little before the near bank. Local coordinates
        // always point towards the center of the crossing and down the face.
        let near = right == frozen
        let surge = near ? power : power*power
        let travel = quiet ? 0 : time + run.distance*0.011
        let offset = right ? 2.14 : 0.0
        let swell = frozen || quiet ? 0 : sin(travel*3.1+offset)*0.013
        let reach = w*((near ? 0.39 : 0.32)*surge + (quiet ? 0.04 : 0.015))
        let base = horizon + h*((near ? 0.21 : 0.11)*surge + 0.014 + swell)
        let width = max(w*0.43,h*0.67)*(near ? 1 : 0.84)
        let rise = (near ? 0.51 : 0.35)*surge + 0.12 + swell
        let height = min(h*rise,width*(frozen ? 1.05 : 0.76))
        let opacity = min(1,power*2.8)*(run.night ? 0.76 : 1)
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x:right ? w : 0,y:base)
        if right { c.scaleBy(x:-1,y:1) }

        // Split the reflection into narrow bands with separate lateral drift.
        for i in 0..<8 {
            let n = Double(i)
            let ripple = 0.012*h*sin(n*2.1+travel*3.4)
            c.saveGState()
            c.clip(to:CGRect(x:-0.05*w,y:h*0.014*n,width:0.53*w,height:h*0.014))
            c.setAlpha(opacity*(0.35-0.043*n))
            c.scaleBy(x:1,y:-0.42)
            c.place(image,reach-width+ripple,-height,width,height)
            c.restoreGState()
        }
        c.setAlpha(opacity)
        c.saveGState()
        c.translateBy(x:reach-width,y:0)
        c.scaleBy(x:1,y:-1)
        let bounds = CGRect(x:0,y:0,width:width,height:height)
        c.clip(to:bounds,mask:Self.wallMask)
        c.draw(image,in:bounds)
        c.restoreGState()
        c.color(0.77,0.96,1,0.36)
        c.oval(0,0,reach,0.007*h)
        guard !quiet else { return }

        // Aerated water fans outwards from the impact. Each jet describes
        // a parabola, with the largest sheets of spray near the leading lip.
        for i in 0..<112 {
            let n = Double(i)
            let phase = travel*(0.73+0.18*cos(n*4))+n*0.618+offset
            let age = phase-floor(phase)
            let u = n/112
            let forward = age*(0.07+0.04*sin(n*7))*h
            let top = (0.025+0.10*u*u)*(0.67+0.32*cos(n*6.7))*h
            let x = reach*u + forward
            let y = (0.018*age + 0.014*sin(n*37))*h - 4*age*(1-age)*top
            let r = h*(0.002+0.011*(1-age)*(1+cos(n*4.1)))
            c.color(0.71,0.92,1,(1-age)*0.43)
            c.oval(x,y,r*2.7,r)
            c.color(0.92,0.99,1,(1-age)*0.92)
            c.oval(x,y-r,r*0.46,r*0.58)
        }

        if frozen {
            // Fragments tumble and accelerate down the calving face.
            for i in 0..<29 {
                let n = Double(i)
                let fall = travel*(0.36+0.12*cos(n))+n*0.733+offset
                let age = fall-floor(fall)
                let size = h*(0.005+0.008*(1+sin(n*17)))
                let x = reach*(0.36+0.27*cos(n*3.77)) + age*h*0.11
                let y = -height*(0.36+0.16*sin(n))*(1-age*age)
                c.saveGState()
                c.translateBy(x:x,y:y)
                c.scaleBy(x:size,y:size)
                c.rotate(by:n+age*4)
                c.color(0.35,0.71,0.90,0.93)
                c.polygon([CGPoint(x:-1,y:-0.1),CGPoint(x:0.5,y:-1.4),
                           CGPoint(x:0.8,y:0.9),CGPoint(x:0.1,y:0.73)])
                c.color(0.91,0.99,1,0.94)
                c.polygon([CGPoint(x:-1,y:-0.1),CGPoint(x:0.5,y:-1.4),CGPoint(x:0.1,y:0.73)])
                c.restoreGState()
            }
        }
    }

    private static let fireGlow = CGGradient(colorSpace:CGColorSpaceCreateDeviceRGB(),colorComponents:[
        1,0.93,0.62,0.98, 1,0.46,0.09,0.74, 1,0.16,0.02,0.28, 0.89,0.08,0.01,0
    ],locations:[0,0.14,0.40,1],count:4)!

    private func eruption(_ c: CGContext, _ volcano: CGImage?, _ power: Double) {
        let base = horizon+h*0.03
        let width = min(w*0.49,h*0.82)*(0.87+power*0.13)
        let height = width*0.315
        let x = w*0.28-cameraX*0.003*w
        let vent = CGPoint(x:x,y:base-height*0.91)
        let drift = quiet ? 0 : run.distance*0.004 + time
        let pulse = quiet ? 1 : 1+0.07*sin(drift*6.3)
        c.setAlpha(power)
        c.drawRadialGradient(Self.fireGlow,startCenter:vent,startRadius:0,
                             endCenter:vent,endRadius:h*0.45*pulse,options:[])
        // Ash expands as it rises and is carried sideways by the wind.
        for i in 0..<60 {
            let n = Double(i)
            let phase = n*0.618 + drift*0.21
            let age = phase-floor(phase)
            let r = h*(0.014+age*0.083)*(0.91+0.25*sin(n*19))
            let px = x+h*age*(0.13*age+0.09*cos(n*4))
            let py = vent.y-h*0.38*age
            c.color(0.16+age*0.13,0.14+age*0.08,0.18+age*0.09,0.46*(1-age))
            c.oval(px,py,r*1.47,r)
        }
        if let volcano {
            c.place(volcano,x-width*0.5,base-height,width,height)
        }
        c.drawRadialGradient(Self.fireGlow,startCenter:vent,startRadius:0,
                             endCenter:vent,endRadius:h*0.13*pulse,options:[])
        guard !quiet else { return }
        c.setLineCap(.round)
        for i in 0..<110 {
            let n = Double(i)
            let phase = n*0.7549 + drift*(0.49+0.19*sin(n*3))
            let age = phase-floor(phase)
            let speed = 0.31*sin(n*31.72)
            let lift = 0.53+0.23*cos(n*8.7)
            let px = x + h*age*speed
            let py = vent.y + h*age*(0.96*age-lift)
            guard py < base else { continue }
            let r = h*(0.0014+0.0012*(1+cos(n*14)))
            let streak = 0.052*h
            c.setStrokeColor(red:1,green:0.23,blue:0.04,alpha:0.92*(1-age))
            c.setLineWidth(1.6*r)
            c.move(to:CGPoint(x:px-streak*speed,y:py-streak*(1.92*age-lift)))
            c.addLine(to:CGPoint(x:px,y:py))
            c.strokePath()
            c.color(1,0.89,0.38,1-age)
            c.oval(px,py,r,r)
        }
    }
}

extension Camera {
    // The shadow, falling body and resting face all use the collision plane.
    // Depth drives the drop so pauses and speed changes cannot desync it.
    func icefall(_ c: CGContext, _ block: Icefall) {
        let z = block.z-run.distance
        let point = project(block.x,z)
        let unit = zoom/(9.6+z)
        let radius = block.iceRadius
        let side = block.channel < block.x ? 1.0 : -1.0
        let span = Icefall.warning-Icefall.splash
        let fall = min(1,(Icefall.warning-z)/span)
        let spray = max(0,(Icefall.splash-z)/11 + run.crashTime*2)
        let fade = min(1,(z+5)/3,(Icefall.warning-z)/3)
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x:point.x,y:point.y)
        c.scaleBy(x:unit,y:hazardVerticalScale(depth:z))
        c.setAlpha(fade)
        c.color(0.01,0.07,0.12,0.64)
        c.oval(0,0,radius*1.24,0.54)
        if z > 0 {
            // Front edge and two stakes stay legible against bright foam.
            let pulse = quiet ? 1 : 0.87+0.13*cos(12*time)
            c.color(1,0.18,0.035,0.54*pulse)
            c.oval(0,0,block.radius,0.52)
            c.setStrokeColor(red:1,green:0.44,blue:0.12,alpha:pulse)
            c.setLineWidth(0.12)
            c.strokeEllipse(in:CGRect(x:-block.radius,y:-0.55,width:2*block.radius,height:1.1))
            for dir in [-1.0,1] {
                let x = dir*block.radius
                c.color(1,0.44,0.05,1)
                c.polygon([CGPoint(x:x,y:0),CGPoint(x:x-0.22,y:-0.87),CGPoint(x:x+0.22,y:-0.87)])
                c.color(1,1,0.83,1)
                c.oval(x,-0.87,0.22,0.09)
            }
        }

        // Break away from the cliff, rotate on the way down, then settle
        // below the surface. Clip the submerged portion at the waterline.
        let lift = (1-fall)*(8.4+5*fall)
        let drift = side*26*(1-fall)
        let sink = spray > 0 ? Icefall.draft*(1-exp(-spray*10)*cos(spray*12)) : 0
        c.saveGState()
        c.clip(to:CGRect(x:-30,y:-30,width:60,height:30))
        c.translateBy(x:drift,y:-lift-radius+sink)
        c.scaleBy(x:side,y:1)
        c.rotate(by:quiet ? 0 : -1.6*(1-fall))
        c.place(art.calving,-radius,-radius,2*radius,2*radius)
        if !quiet && fall < 1 {
            for i in 0..<19 {
                let n = Double(i)
                let r = 0.035+0.09*(1+cos(n*5))
                let angle = n*8.3+fall
                let d = radius+0.2+fall*(1.4+cos(n*7))
                let px = d*cos(angle), py = d*sin(angle)
                c.color(0.74,0.93,1,0.94)
                c.polygon([CGPoint(x:px-r,y:py+r),CGPoint(x:px+r,y:py),CGPoint(x:px,y:py-r)])
            }
        }
        c.restoreGState()

        guard spray > 0 else { return }
        c.setStrokeColor(red:0.8,green:0.98,blue:1,alpha:0.84)
        c.setLineWidth(0.1)
        let spread = radius+min(1,spray)*1.9
        c.strokeEllipse(in:CGRect(x:-spread,y:-0.34,width:2*spread,height:0.68))
        guard !quiet else { return }
        for i in 0..<170 {
            let n = Double(i), age = spray*(0.9+0.45*cos(n))
            guard age < 1 else { continue }
            let reach = radius*(0.8+0.22*sin(n*9))+age*(2.1+sin(4*n))
            let px = (i.isMultiple(of:2) ? reach : -reach)
            let py = 0.16*sin(7*n)-4*age*(1-age)*(1.08+cos(1.9*n))
            let r = (0.09+0.07*cos(n*7))*(1-age)
            c.color(0.79,0.94,1,0.66*(1-age))
            c.oval(px,py,r*1.5,r*1.9)
            c.color(1,1,1,0.91*(1-age))
            c.oval(px,py-r,r*0.54,r)
        }
    }
}
