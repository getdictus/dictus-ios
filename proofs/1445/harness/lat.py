p='DictusKeyboard/Vendored/Controllers/LongPressController.swift'
t=open(p).read()
a='''        let samples = event?.coalescedTouches(for: own) ?? [own]
        for sample in samples {
            move(to: sample.location(in: view), at: sample.timestamp)
        }
'''
assert t.count(a)==1
t=t.replace(a,'''        let t0 = CACurrentMediaTime()
'''+a+'''        let t1 = CACurrentMediaTime(); let ts = own.timestamp
        DispatchQueue.global(qos: .utility).async { Logger(subsystem: "com.pivi.dictus", category: "trackpad").debug("lat1404 handler_us=\\((t1 - t0) * 1e6, privacy: .public) touch_ms=\\((t1 - ts) * 1e3, privacy: .public)") }
''')
open(p,'w').write(t)
