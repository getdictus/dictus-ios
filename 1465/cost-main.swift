import Foundation
let cases: [(String, String, [String])] = [
  ("fr prose", "fr", "J'ai compté mille soixante-cinq personnes et trois virgule cinq pour cent de plus à quatorze heures trente le sept décembre avec des amis pour la fête de ce soir".split(separator: " ").map(String.init)),
  ("fr ordinals", "fr", ["la", "vingt-deuxième", "deux", "cent", "cinquantième", "quatre-vingt-dixième"]),
  ("fr one run", "fr", ["vingt", "trois", "deux", "cent"]),
  ("fr millions", "fr", ["des", "millions", "nonante", "et", "un"]),
  ("en prose", "en", "We have fifteen tickets and the twenty-first of May at two thirty for three hundred people in the room back in nineteen eighty-four and then some".split(separator: " ").map(String.init)),
  ("en hyphens", "en", ["twenty", "twenty-dollar", "May", "one", "twenty", "first"]),
]
func ms(_ t: String, _ l: String) -> Double {
  var v: [Double] = []
  for _ in 0..<15 { let s = DispatchTime.now().uptimeNanoseconds; _ = SpokenNumbers.converted(t, languageCode: l); v.append(Double(DispatchTime.now().uptimeNanoseconds - s) / 1e6) }
  return v.sorted()[7]
}
for (n, l, w) in cases {
  let r = [1500, 3000, 6000, 12000].map { k in String(format: "%7.2f", ms((0..<k).map { w[$0 % w.count] }.joined(separator: " "), l)) }
  print(n.padding(toLength: 12, withPad: " ", startingAt: 0), r.joined(separator: " "))
}
