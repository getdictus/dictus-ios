# Undo chip after tab, iPad Pro 13" (M5), iOS 27.2 simulator, French

Before: keyboard code of 7cf9ae79. After: local commit 51e2043a. The text after the fix, chip tapped:

```
  bureai + tab: 'de bureau\t', undo: 'de bureai\t'
  bureai + returnKey: 'de bureai\n', undo: 'de bureai\n'
  bureai + tab: 'De bureai\t', undo: 'De bureai\t'
  shift, tab, a: 'e \ta'
  .?123, tab, space, z: 'a \t z'
```

Lines 2 and 3 show no correction: Dictus remembers the undo of line 1. tab-undone.png is taken after line 3; its first line of text holds the undone word and its tab.
