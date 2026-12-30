import Foundation

extension Checks {
    static func perilChecks() {
        let dt = 1.0/120
        for level in Level.allCases {
            let wakes = Voyage(level:level).wakes
            let disaster: Peril = level.isPolar ? .glacier : (level == .caldera || level == .comet ? .eruption : .tsunami)
            var quick = PerilRun()
            var distance = 410.0
            while distance < 1500 {
                distance += 36*dt
                let caught = quick.update(level:level,distance:distance,speed:36,dt:dt)
                let shark = (435..<605.0).contains(distance)
                let hazard = (1100..<1260.0).contains(distance)
                let expected: Peril = shark ? .shark : (hazard ? disaster : .none)
                precondition(!caught && quick.event == expected)
                precondition(quick.escapes == (distance >= 1260 ? 2 : distance >= 605 ? 1 : 0))
                precondition((0...1).contains(quick.intensity) && (0...1).contains(quick.danger))
                if expected == .none {
                    precondition(quick.intensity == 0 && quick.danger == 0)
                } else {
                    precondition(!(665...785).contains(distance))
                    precondition(!wakes.contains { ($0.start...$0.end).contains(distance) })
                    if (515...570).contains(distance) || (1180...1230).contains(distance) {
                        precondition(quick.intensity == 1 && quick.danger == 0)
                    }
                }
            }

            for start in [435.0,1100] {
                let expected: Peril = start == 435 ? .shark : disaster
                var slow = PerilRun()
                precondition(!slow.update(level:level,distance:start,speed:12,dt:0))
                precondition(slow.event == .none && slow.danger == 0)
                var z = start
                while z < start + 100 {
                    let prior = slow.danger
                    z += 12*dt
                    if slow.update(level:level,distance:z,speed:12,dt:dt) { break }
                    precondition(slow.event == expected && slow.danger > prior)
                }
                precondition(slow.event == expected && slow.danger == 1 && slow.escapes == 0)
                precondition(!expected.name.isEmpty && !expected.hint.isEmpty && !expected.crashText.isEmpty)
                // A caught rider cannot earn an escape by crossing the finish later.
                precondition(slow.update(level:level,distance:1500,speed:38,dt:dt))
                precondition(slow.event == expected && slow.escapes == 0)
            }
        }

        // Start in the same clear water at identical speed. Staying left misses
        // all boosts. Steering to the three currents saves the second board.
        let gear = Journal()
        for steer in [false,true] {
            var ride = Voyage()
            ride.launch(1,gear:gear,variant:0)
            ride.distance = 434
            ride.passed = ride.marks.prefix { $0.z <= ride.distance }.count
            ride.speed = 23
            ride.vertical = 0
            ride.x = -2.55
            ride.steer(ride.x)
            var recovered = false
            while !ride.finished && ride.distance < 606 && ride.time < 15 {
                if steer && ride.distance >= 440, let current = ride.marks[ride.passed...].first(where: { $0.kind == .current }) {
                    ride.steer(current.x)
                }
                let prior = ride.peril.danger
                _ = ride.step(dt,gear:gear)
                if ride.peril.event == .shark && ride.peril.danger < prior { recovered = true }
            }
            if steer {
                precondition(!ride.finished && ride.distance >= 606 && ride.chain == 3 && recovered)
                precondition(ride.peril.escapes == 1 && ride.peril.event == .none)
                precondition(ride.earned >= 15 + 1 + 2 + 3)
            } else {
                precondition(ride.finished && ride.crash == .caught && ride.speed == 0)
                precondition(ride.peril.event == .shark && ride.peril.escapes == 0 && ride.peril.danger == 1)
            }
        }
        print("PASS two escapes on every course, slow catches, and recovery by steering into currents")
    }
}
