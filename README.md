# Space Game

Space Game is an offline iOS game about delivering bricks across the solar system. Start on Earth, collect one brick per local day while traveling, and deliver it at its destination. Spend your earnings on cargo space, radar range, or engine speed. Tap the flight readout to choose a course. If you are still traveling after the launch date, you can collect a manual speed boost each local day. The game saves your progress on the device.

## Build

The app supports iOS 15 and later, and uses Apple's SDK frameworks. Build the Xcode project from the command line:

```sh
xcodebuild -project 'Space Game 2.xcodeproj' -scheme 'Space Game 2' \
  -destination 'generic/platform=iOS Simulator' build
```

## The map

The app calculates 3D positions at the start of each local calendar day and projects them onto a 2D map. Pinch to zoom, then drag with one finger once the flight panel hides to tilt the view. Twist with two fingers to roll the view. Double-tap the map while zoomed out to return to the default close-up. Trails extend back roughly a quarter of an orbit, with moons shown relative to their parent bodies.

The main planets use [JPL's approximate orbital equations](https://ssd.jpl.nasa.gov/planets/approx_pos.html). Many moons use orbits fitted to the original Horizons data. Your radar range controls which bodies and trails are visible.

<img src="gifs/zoom-out.gif" width="350" alt="Zooming out on the solar system map">
