# iPad root on one adaptable sidebar (#1346, PR #1363)

Simulators, French. Before: develop `a9860871`, default settings. After: app code of `037fa31c` (later commits only change the verification map).

- `mini-*`: iPad mini, iOS 26.5. `pro13-*`: iPad Pro 13-inch, iOS 26.5. `iphone-*`: iPhone.
- `mini-after-chevron-portrait`: on iOS 26.5 « Réglages » is behind the arrow of the tab bar.
- `mini-after-sidebar-over-portrait`: the sidebar opened in portrait.
- `mini-after-narrowed-from-history`: the window narrowed while on Historique.
- `pro13-after-prohub-from-sidebar`: the Pro row at the foot of the sidebar, tapped.

The history is made-up data. No model was downloaded: the « Small » model is only marked as present.

## Window width changes (review of `90d82451`)

iPad mini, iOS 26.5. `resize-before-*`: app code of `90d82451`. `resize-after-*`: the fix.

1. Settings, Clavier, Sons in the full window. 2. The window narrowed: before, back to the list; after, Sons is still open. 3. Widened again: before, Clavier; after, Sons.
4. The History sheet in the narrow window. 5. Widened: before, the sheet stays over the tabs; after, the Historique tab.
