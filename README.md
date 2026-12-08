# Space Game

Space Game is an offline iOS game about delivering bricks across the solar system. Start on Earth, collect one brick per local day while traveling, and deliver it at its destination. Spend your earnings on cargo space, radar range, or engine speed. Tap the flight readout to choose a course. The eight-hour boost timer starts when you depart a dock or collect a boost. Changing destinations mid-flight keeps the timer running. The game saves your progress on the device.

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

The map and radar update planet, moon, and rocket positions together each frame, targeting 60 frames per second. Orbit trails follow their bodies each frame and refresh their shape once per second. The player’s clock measures the wait until docking. The base boost halves the remaining wait, with upgrades and cargo modifying the multiplier. On both maps, elapsed flight time sets the rocket’s position between the moving launch site and the destination’s current surface. The nose faces the destination. A boost preserves the current position along the route, and a reroute starts at the rocket’s position in space. The ship stays below light speed in solar-system time. The solar-system clock gains time during flight, including offline travel, and keeps that lead after docking. The flight panel shows the lead once it reaches one second. Boost cooldowns, freight windows, and notifications follow player time.

The 2D map projects the same orbits shown on the radar. Pinch to zoom, then drag with one finger once the flight panel hides to tilt the view. Twist with two fingers to roll the view. Double-tap the map while zoomed out to return to the default close-up. Trails extend back roughly a quarter of an orbit, with moons shown relative to their parent bodies.

The main planets use [JPL's approximate orbital equations](https://ssd.jpl.nasa.gov/planets/approx_pos.html). Many moons use orbits fitted to the original Horizons data. The 2D map draws only the closest radar contact by surface distance. An unidentified contact appears as a faded trail with a `???` label. The 3D radar shows `???` labels and trails for planets and dwarf planets beyond its current base range through the next radar upgrade's range. Opacity fades linearly from 100% at the inner edge to 5% at the outer cutoff.

<img src="gifs/zoom-out.gif" width="350" alt="Zooming out on the solar system map">
