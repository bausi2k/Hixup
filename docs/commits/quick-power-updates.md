# feature/quick-power-updates

- Commit: db628e4 – feat: calmer live power tile with optional Quick Power Updates
- `PowerUpdatePace` (HixupCore): calm 3 s / 15 s / 2,5 s (Standard), quick 1 s / 5 s / 1,2 s
- `LivePowerSampler(pace:)`, `LivePowerModel.run(pace:)`; Dashboard startet die Messung neu, wenn das Tempo wechselt
- Einstellung „Quick Power Updates“ unter Darstellung (`@AppStorage("quickPowerUpdates")`)
- Tests: 375 grün
