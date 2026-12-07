// devprobe: prints what DeviceKit says about the simulator it runs in (#1156 proof, throwaway).
import Foundation
let d = Device.current
let env = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? "nil"
print("DEVPROBE model=\(env) Device.current=\(d) diagonal=\(d.diagonal) isPhone=\(d.isPhone)")
