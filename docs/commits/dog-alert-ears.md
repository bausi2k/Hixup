# bugfix/dog-alert-ears

- Commit: 4b3569f – fix: alert dog pricks its ears instead of wiggling
- Neues Symbol `hixup.dog.alert.ears` (Ebenen body, ear, legs, tail)
- `MascotPose.frameInterval`, Alarm-Takt 0,5 s: 8 Takte Ohren unten, 2 Takte oben
- `.wiggle.byLayer` entfernt; Alarm und Galopp laufen über dieselbe TimelineView
- Tests: 377 grün
