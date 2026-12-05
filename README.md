# Space Game

Space Game is an offline iOS game about delivering bricks across the solar system. Start on Earth, collect one brick per local day while traveling, and deliver it at its destination. Spend your earnings on cargo space, radar range, or engine speed. Tap the flight readout to choose a course. While in flight, you can collect a manual speed boost eight hours after setting a course or collecting the previous boost. The game saves your progress on the device.

The game is a long-form strategy puzzle about planning several deliveries ahead. A brick bound for Mars might pay for your next upgrade, but carrying it there may mean passing up another delivery along the way.

The [code map](docs/code-map.md) lists app entry points, gameplay systems, and checks.

## Build

The app supports iOS 15 and later, and uses Apple's SDK frameworks. Build the Xcode project from the command line:

```sh
xcodebuild -project 'Space Game 2.xcodeproj' -scheme 'Space Game 2' \
  -destination 'generic/platform=iOS Simulator' build
```

## Gameplay balance simulator

Run `python3 tools/balance/run.py` from the repository root on a Mac with Swift and Python 3. The [balance study](docs/gameplay-balance.md) includes the boost and freight recommendation, the measured trade-offs, and commands for changing the constants and player schedules.

## The map

The map and radar update planet, moon, and rocket positions together each frame, targeting 60 frames per second. Orbit trails follow their bodies each frame and refresh their shape once per second. Launching locks in the arrival time, and the rocket moves toward the destination’s current surface as time passes. Within a planetary system, the start point follows the departure body throughout the flight. Between systems, the influence of the moving departure body fades to zero halfway through the trip. Rerouting sets a new fixed starting point at the rocket’s current position and calculates a new arrival time. A boost shortens the remaining time.

The 2D map projects the same orbits shown on the radar. Pinch to zoom, then drag with one finger once the flight panel hides to tilt the view. Twist with two fingers to roll the view. Double-tap the map while zoomed out to return to the default close-up. Trails extend back roughly a quarter of an orbit, with moons shown relative to their parent bodies.

The main planets use [JPL's approximate orbital equations](https://ssd.jpl.nasa.gov/planets/approx_pos.html). Many moons use orbits fitted to the original Horizons data. Radar shows the three nearest planets or dwarf planets beyond its range as faded trails with `???` labels.

<img src="gifs/zoom-out.gif" width="350" alt="Zooming out on the solar system map">
