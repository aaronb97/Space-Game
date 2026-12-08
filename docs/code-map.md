# Space Game code map

## Start here

AppDelegate.swift launches the UIKit app. SceneDelegate, in the same file,
creates the window and installs GameViewController. The controller presents
GameScene in an SKView and forwards foreground events to GameScene.resume().

GameScene handles input, coordinates views, and saves gameplay changes. Its
update and refresh methods advance GameProgress and give the 2D map and 3D
radar the same body positions and ship pose. The balance simulator compiles
the gameplay model directly.

## Source folders

Paths are relative to the repository root.

- Space Game 2/Other swift files/ — app delegates, GameScene, gameplay model,
  catalogs, 2D projection, and trails
- Space Game 2/View Controllers/ — GameViewController.swift
- Space Game 2/Views/ — console, cargo panel, boost display, and 3D radar
- Space Game 2/Nodes/ — 2D body and label nodes
- Space Game 2/RadarAssets/ — 3D textures and rocket model
- tools/balance/ — model checks and campaign simulator

## Where to make a change

### Course, ETA, and docking

- GameProgress.swift — previewCourse, setCourse, advance, and Flight.mapLocation
  calculate the trip, update the ship's pose, and handle arrival.
- ConsoleView.swift formats the destination picker and course estimates.
  GameScene.buttonPressed checks radar reachability before setting a course.

### Boosts and notifications

- GameProgress.swift — Flight.boostCooldown, canBoost, claimBoost, and
  nextBoostReminder govern boost timing and eligibility.
- GameScene.boostFlight updates the readout and reschedules reminders.
  BoostReminder in AppDelegate.swift schedules the boost notification.
- BoostOdometer.swift renders speed and countdown animations.

### Freight offers and delivery

- GameProgress.swift — DailyCargoOffer tracks offer state. Use drawOffer and
  rerollOffer for offer selection, loadBrick for loading, and deliverBrick for
  delivery and payment.
- BrickCatalog.swift defines shapes, rewards, rules, and collection windows.

### Cargo grid and placement

- CargoBay.swift defines coordinates and occupancy. permits validates a
  placement and firstPlacement searches for a fit.
- CargoView.swift renders the grid and inventory. The cargo extension in
  GameScene.swift routes taps to model actions.

### Upgrades and saves

- GameProgress.swift — ShipUpgrade defines prices and level caps, and purchase
  validates and charges for upgrades. The save and load methods use
  UserDefaults with separate Debug and Release keys.
- GameScene.updateUpgrades builds the upgrade panel.

### Solar system and contacts

- OrbitCatalog.swift defines destinations, positions, motion, and trail samples.
- GameProgress.swift — Radar.reachable selects destinations within radar range.
  Radar.closestMapContact selects one contact for the 2D map. Radar.sceneContacts
  selects the 3D contacts. GameScene.refreshRadar updates each renderer's contacts
  and trails.

### 2D map and pinch transition

- GameScene.renderMap draws the SpriteKit map. GameScene.setPinchSpan controls
  the transition to 3D radar.
- MapCamera.swift handles projection. OrbitTrailLayer.swift draws projected
  trails. Planet.swift and PlanetLabel.swift define the body and label nodes.

### 3D radar

- RadarView.swift handles the SceneKit camera, gestures, and body updates.
- RadarArtwork.swift builds bodies, trails, and the rocket. RadarLabel.swift
  handles label placement and occlusion.

## Checks and build

Run the gameplay model checks from the repository root.

    python3 tools/balance/run.py --check

tools/balance/Checks.swift covers orbital trails, flight poses, radar contacts,
save compatibility, boost timing and reminders, freight windows, and a
delivery-to-upgrade flow.

Run progression or tuning experiments with:

    python3 tools/balance/run.py

tools/balance/Campaign.swift drives simulated visits and decisions using the
gameplay model. tools/balance/experiment.json configures the runs.
docs/gameplay-balance.md explains the assumptions and results.

For app integration, see the Build section of README.md.
Space Game 2.xcodeproj/project.pbxproj lists app sources and bundled resources.
