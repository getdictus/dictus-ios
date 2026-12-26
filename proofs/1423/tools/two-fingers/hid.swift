// Two staggered fingers on a simulator, for #1387, through the framework of the installed `axe` 2.3.0.
// hid <udid>, then one JSON line per gesture on stdin: [[t, "down"|"up", x, y], [t, "down"|"up", x1, y1, x2, y2], ...]
// t in seconds since the first step. Prints the real time of each step.
import Foundation
import FBControlCore
import FBSimulatorControl
let udid = CommandLine.arguments[1]
let spot = CommandLine.arguments.count > 3 ? (Double(CommandLine.arguments[2])!, Double(CommandLine.arguments[3])!) : (372, 560)
let control = try FBSimulatorControl.withConfiguration(FBSimulatorControlConfiguration(deviceSetPath: nil, logger: nil, reporter: nil))
guard let simulator = control.set.simulator(withUDID: udid) else { print("no simulator"); exit(1) }
let hid = try await FBSimulatorHID.ready(for: simulator)
// The first contact of a new connection reaches the screen a second late (seen on video): spend it on an empty spot.
func spare() async throws { for d in [FBSimulatorHIDDirection.down, .up] { try await FBSimulatorHIDEvent.touch(direction: d, x: spot.0, y: spot.1).sendAsync(on: hid); usleep(60_000) } }
try await spare(); usleep(1_300_000)
print("ready \(hid)"); fflush(stdout)
while let line = readLine() {
    guard let steps = try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [[Any]] else { print("bad"); continue }
    // A contact after a pause can come late too: keep the connection awake until the gesture.
    for _ in 0..<3 { try await spare(); usleep(150_000) }
    let start = DispatchTime.now().uptimeNanoseconds; var times: [String] = []
    for s in steps {
        let t = (s[0] as! NSNumber).doubleValue, v = s[2...].map { ($0 as! NSNumber).doubleValue }
        let direction: FBSimulatorHIDDirection = (s[1] as! String) == "down" ? .down : .up
        let wait = t - Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9
        if wait > 0 { usleep(UInt32(wait * 1e6)) }
        let event: FBSimulatorHIDEvent = v.count == 2 ? .touch(direction: direction, x: v[0], y: v[1])
            : .twoFingerTouch(direction: direction, finger1: CGPoint(x: v[0], y: v[1]), finger2: CGPoint(x: v[2], y: v[3]))
        try await event.sendAsync(on: hid)
        times.append(String(format: "%.3f", Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9))
    }
    print("done " + times.joined(separator: " ")); fflush(stdout)
}
try? await hid.waitBeforeDisconnect()
hid.disconnect()
