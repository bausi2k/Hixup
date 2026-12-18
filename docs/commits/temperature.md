# feature/temperature

- Commit: dcad24c – feat: CPU and GPU temperature with thermal level in dashboard
- `SMCConnection` (neu): gemeinsame SMC-Verbindung, Schlüssel aufzählen und `flt ` lesen; `SMCPowerSensor` nutzt sie
- `SMCTemperatureSensor`, `TemperatureSummary` (heißester Wert je Gruppe, 20…125 °C), `ThermalCollector`
- `ThermalSample` in `Snapshot`/`TrendPoint`, Spalten `t_cpu`, `t_gpu`, `t_level` mit Migration
- `ThermalSpans`, `FigureLevel.thermal`, `FigureFill.temperature`, `StatusPresentation.temperatureText`
- Dashboard: Kachel „Temperatur CPU“, Diagramm mit Bändern (`HistoryChart.bands`)
- Tests: 392 grün; am M4 Pro geprüft: Werte landen in der Datenbank
