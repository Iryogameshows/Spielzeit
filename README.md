# Spielzeit

Addon für OctoWoW (Client 1.12, Interface 11200). Zeigt in einem kleinen Fenster:

- **Gesamt**: komplette Spielzeit des Charakters, auch vor der Installation
- **Dieses Level**: Zeit seit dem letzten Levelaufstieg
- **Sitzung**: Zeit seit dem Einloggen; Pausen unter 5 Minuten zählen als dieselbe Sitzung

Die Gesamtzeit kommt vom Server (wie `/played`), das Addon zählt ab dort weiter.

## Installation

Den Ordner als `Spielzeit` nach `Interface\AddOns` legen und WoW komplett neu
starten. Der Ordnername muss genau `Spielzeit` heißen.

## Bedienung

| Aktion | Wirkung |
|---|---|
| Linke Maustaste ziehen | Fenster verschieben |
| `/sz` oder `/spielzeit` | ein- und ausblenden |
| `/sz reset` | zurück an den Startplatz |

## Test

```
py -3.12 tests/test.py
```

Braucht eine 64-Bit-`lua51.dll`; ohne Angabe wird die aus OBS Studio benutzt.
