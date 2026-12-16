import AppKit
let font = NSFont.systemFont(ofSize: 17)
let line = "Deuxième ligne, un peu plus longue que la première."
var xs:[Double]=[0]
for i in 1...line.count { let s=String(line.prefix(i)); xs.append(Double((s as NSString).size(withAttributes:[.font:font]).width)) }
for (o,ap,dbefore) in [(150,12,11),(400,19,13),(1000,27,18),(2000,34,18)] {
  print(o, "apple +\(ap) x=\(String(format:"%.1f",xs[ap])) gain=\(String(format:"%.2f",xs[ap]/80))  dictus +\(dbefore) x=\(String(format:"%.1f",xs[dbefore])) gain=\(String(format:"%.2f",xs[dbefore]/80))")
}
print(xs.enumerated().map{"\($0.offset):\(String(format:"%.0f",$0.element))"}.joined(separator:" "))
