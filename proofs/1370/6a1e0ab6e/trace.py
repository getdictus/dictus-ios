# trace.py <KeyboardView.swift>: temporary trace + reloadData count. NEVER commit.
import sys
p=sys.argv[1]; s=open(p).read(); head="sizedGrid" in s
def r(a,b,n=1):
    global s; assert s.count(a)==n,(s.count(a),a); s=s.replace(a,b)
r("collectionView = UICollectionView(frame: CGRect.zero","collectionView = TraceGrid(frame: CGRect.zero")
s+='''
final class TraceGrid: UICollectionView {
    static var total = 0
    override func reloadData() {
        TraceGrid.total += 1
        let from = Thread.callStackSymbols.dropFirst().prefix(4).joined(separator: " < ")
        NSLog("GT reloadData #%d self=%@ window=%d from=%@", TraceGrid.total, "\\(bounds.size)", window == nil ? 0 : 1, from)
        super.reloadData()
    }
}
'''
r('''    override var bounds: CGRect {
        didSet {
''','''    private var seenByDidSet = CGSize(width: -1, height: -1)
    override var frame: CGRect { didSet { NSLog("GT frame.set %@ -> %@", "\\(oldValue)", "\\(frame)") } }
    override func didMoveToWindow() { super.didMoveToWindow(); NSLog("GT window=%d view=%@", window == nil ? 0 : 1, "\\(ObjectIdentifier(self))") }
    override var bounds: CGRect {
        didSet {
            seenByDidSet = bounds.size
            NSLog("GT bounds.didSet %@ -> %@", "\\(oldValue.size)", "\\(bounds.size)")
''')
r('''        collectionView.reloadData()
    }

    func numberOfSections''','''        NSLog("GT calculateRows page=%@ bounds=%@ slots=%@", "\\(page)", "\\(bounds.size)", planeSlots.map { "\\($0.count) rows, right edge \\($0.first?.last?.hit.maxX ?? -1)" } ?? "nil")
        collectionView.reloadData()
    }

    func numberOfSections''')
q='''layout _: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
'''
r(q,q+'''        if indexPath.item == 0, indexPath.section == 0 {
            NSLog("GT sizeForItem bounds=%@ grid=%@ slotsRight=%@", "\\(bounds.size)", "\\(collectionView.bounds.size)", "\\(planeSlots?.first?.last?.hit.maxX ?? -1)")
        }
''')
q='''layout _: UICollectionViewLayout, sizeForItemAt'''
if head:
    r('''        super.layoutSubviews()
        guard bounds.width > 0''','''        super.layoutSubviews()
        NSLog("GT layoutSubviews bounds=%@ sizedGrid=%@ %@", "\\(bounds.size)", "\\(sizedGrid ?? .zero)", seenByDidSet == bounds.size ? "seen" : "MISSED by didSet")
        guard bounds.width > 0''')
    r('''        DispatchQueue.main.async { [weak self] in
            guard let self, self.bounds.width > 0, self.sizedGrid''','''        DispatchQueue.main.async { [weak self] in
            NSLog("GT deferred check bounds=%@ sizedGrid=%@", "\\(self?.bounds.size ?? .zero)", "\\(self?.sizedGrid ?? .zero)")
            guard let self, self.bounds.width > 0, self.sizedGrid''')
open(p,"w").write(s)
