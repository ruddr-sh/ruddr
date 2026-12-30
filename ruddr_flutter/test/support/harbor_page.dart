// A Markdown page of a harbor's, with each thing that a page can hold, for the
// captures of where you read it (A756).

/// Its words, on the desktop and the phone alike.
const harborPage = '''
# The harbor's tides

High water comes **twelve minutes** later each day, so a berth that was dry at noon isn't the next day. The [chart](https://tides.example/chart) has the year, and `tides.csv` what the gauge read.

> [!NOTE]
> The gauge is read by hand on Sundays.

## Before a berth is given

- [x] Read the gauge
- [ ] Sound the bar, where the sand moves in winter
- [ ] Tell the harbor master

1. The boat's draught, in meters
2. The depth at the berth
3. The hour of low water

| Berth | Depth | Dry at low water |
|---|---:|---|
| The near quay | 2.4 m | never |
| The far quay | 0.8 m | twice a day |

```dart
/// Whether a boat floats at the berth all day.
bool floats(Berth berth, Boat boat) => berth.depthAtLow > boat.draught;
```

> A berth is given for the season, and kept as long as its boat comes back.

The far quay takes no boat of more than ten meters.
''';
