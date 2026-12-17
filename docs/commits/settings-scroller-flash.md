# bugfix/settings-scroller-flash

- Commit: a774bdd – fix: no scroller flash when toggling fine-tuning in settings
- `pane()` in SettingsView: `.scrollDisabled(true)` und `.scrollIndicators(.never)`; das Fenster wächst per `fixedSize` mit
- UI-only, Prüfung visuell durch Klaus
