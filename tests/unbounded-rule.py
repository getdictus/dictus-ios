# THROWAWAY, never committed: the rule not limited to a recording. Run from the worktree root on the fix commit;
# the two "out-of-date cancel" tests must fail. Undo: git checkout -- DictusCore/Sources/DictusCore/KeyboardSignalPolicy.swift
p='DictusCore/Sources/DictusCore/KeyboardSignalPolicy.swift'; s=open(p).read()
a='!(status == .recording && liveRequestID == nil)'; assert s.count(a)==1
open(p,'w').write(s.replace(a,'!([.recording, .transcribing, .processing].contains(status) && liveRequestID == nil)'))
