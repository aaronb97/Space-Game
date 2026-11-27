# Space Game

Space Game is an offline iOS game about traveling to planets, moons, and stars in real time. You start on Earth and depart at 50,000 km/h. During a trip, a speed boost becomes available every 12 hours. The app applies it while you play or when you next open the game. Trips and discovered destinations are saved on the device. Tap the flight panel to choose a destination or change course during a trip.

## Build

The app supports iOS 15 and later, and uses Apple's SDK frameworks. Build the Xcode project from the command line:

```sh
xcodebuild -project 'Space Game 2.xcodeproj' -scheme 'Space Game 2' \
  -destination 'generic/platform=iOS Simulator' build
```

## The map

The app calculates 3D positions at the start of each local calendar day and projects them onto a 2D map. Pinch to zoom, then drag with one finger once the flight panel hides to tilt the view. Twist with two fingers to roll the view. Double-tap the map while zoomed out to return to the default close-up. Trails extend back roughly a quarter of an orbit, with moons shown relative to their parent bodies.

The main planets use [JPL's approximate orbital equations](https://ssd.jpl.nasa.gov/planets/approx_pos.html). Minor bodies and many moons use orbits fitted to the original Horizons data. Distant stars have fixed positions on the map.

<img src="gifs/zoom-out.gif" width="350" alt="Zooming out on the solar system map">
