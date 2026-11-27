# Space Game

Space Game is an offline iOS game about traveling to planets, moons, and stars in real time. You start on Earth and depart at 50,000 km/h. During a trip, a speed boost becomes available every 12 hours. The app applies it while you play or when you next open the game. When you land, you collect the destination's flag. Trips, flags, and discovered destinations are saved on the device.

## Build

The app supports iOS 15 and later, and uses Apple's SDK frameworks. Build the Xcode project from the command line:

```sh
xcodebuild -project 'Space Game 2.xcodeproj' -scheme 'Space Game 2' \
  -destination 'generic/platform=iOS Simulator' build
```

## The map

The app calculates positions at the start of each local calendar day. The map projects the resulting orbits onto the ecliptic plane. The main planets use [JPL's approximate orbital equations](https://ssd.jpl.nasa.gov/planets/approx_pos.html). Minor bodies and many moons use orbits fitted to the original Horizons data. Distant stars have fixed positions on the map.

<img src="gifs/zoom-out.gif" width="350" alt="Zooming out on the solar system map">
