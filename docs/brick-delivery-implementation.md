# Brick delivery implementation plan

A player launches from Earth, draws freight while traveling, taps a legal space in the cargo bay, and delivers the brick at its named body. Earnings buy a larger bay, greater radar range, or a faster base engine. The first playable milestone is a complete Earth–Moon delivery, including a restart mid-flight and a purchase after landing.

## Features to ship

| Feature | Player-facing behavior |
|---|---|
| World and navigation | 24 landable addresses across four rocky planets and 20 moons. The Sun and four giant planets appear as scenery within radar range. Other objects are removed from the active game. Unreachable addresses show as **???** in the picker and have no body, label, or trail on the map. A confirmed course can finish if the target later leaves range. |
| Daily freight | One successful placement per local day, in flight only, available immediately after launch. One initial offer and two optional rerolls. An unclaimed offer pauses on landing and can resume on another flight that day. |
| Cargo puzzle | Start with a 2 × 3 bay divided into 4 × 6 half-unit subcells. Tap to place exact footprints. Support allowed quarter-turns, wall mounting, neighbor restrictions, moving cargo, and confirmed discard. Earth Brick is fixed at 2 × 1. Moon Brick is 0.5 × 1. |
| Deliveries | Start at zero space money. Dock at the matching body to exchange one brick. Each type has a distance-tiered base reward, a 50% first-delivery bonus, and declining repeat payouts with a floor. |
| Upgrades | Independent tracks share prices of 10, 20, 35, 50, 70, 95, 120, 150, 185, 225 up to their respective caps. Cargo adds one unit per axis up to 7 × 8. Radar has six upgrades. Engines have ten and start at 50,000 km/h, multiplying by 1.5 per level. |
| Flight boost | Launch uses the day's boost opportunity at base speed. On later local dates during that flight, a manual claim doubles speed and halves remaining time. Landing forfeits an unused boost for the arrival date. The brick allowance is independent. |
| Main panel | Cargo and Upgrades icons sit at the top left. Both screens reuse the course picker's expansion and return animation. In flight, Collect Brick occupies the course-button slot, tapping the readout opens the picker, and the boost has its own action and midnight countdown. |

The [design and reward tables](brick-delivery-plan.md) and [footprint chart](brick-footprints.svg) specify the individual bodies, dimensions, masks, and packing restrictions.

## Final reroll decision

| At the second reroll | Action |
|---|---|
| Either rejected offer had a legal placement | Use the ordinary draw. |
| Both rejected offers had zero legal placements | Make one 50/50 choice for this daily offer. Heads uses fitting alternatives, tails uses the ordinary eligible alternatives. |
| The chosen pool has alternatives | Prefer types unseen that day within that pool, exclude the current offer, draw uniformly, then spend the reroll. An ordinary draw may also happen to fit. |
| The chosen pool is empty | Keep the current offer and reroll. Persist the decision so another tap, panel reopening, or app restart cannot flip the coin again. Recompute candidates when cargo or radar changes. |

Evaluate “could fit” across the whole current bay and all permitted rotations when the player rejects an offer. Tapping an invalid cell does not qualify an otherwise placeable brick. Keep the first rejection's result even if cargo changes before the second. Record the second rejection and coin result together when the final reroll is first evaluated.

## Implementation sequence

### 1. Define bodies, bricks, and the fresh-save format

In **OrbitCatalog.swift**, distinguish landable destinations from scenery, expose the parent system, and keep orbital parents ahead of their moons. Retain the Earth–Moon barycenter correction. Remove the Pluto–Charon correction alongside those bodies: the current implementation force-unwraps both positions. In a new **BrickCatalog.swift**, define stable IDs, display names, destination mapping, integer half-cell masks, rotations, packing rules, and base rewards. Use those IDs throughout cargo and delivery history.

In **GameProgress.swift**, use a fresh save key for the delivery build. On first launch, initialize the ship on Earth with an empty hold, zero money, and level-0 upgrades. On later launches, restore the current-format save, including flight state, visits, wallet, upgrades, cargo instances with integer anchors and rotations, delivery counts, daily offer state, and the latest boost day. Add new Swift source files to the app target in **project.pbxproj**.

### 2. Implement and verify packing independently of UIKit

In a new **CargoBay.swift**, use Swift `Int` for dimensions, masks’ cell coordinates, and anchors, with the origin at the lower left. Derive bay width and height from cargo level L as `4 + 2 * L` and `6 + 2 * L`. Compute player-facing dimension labels as `Double(subcells) / 2` so odd lengths display correctly. At maximum level the 14 × 16 grid displays as 7 × 8. One placement validator checks bounds, overlap, wall contact, and both pieces' rules along shared edges. A move ignores its own previous footprint until the new position commits. Growing the bay adds space above and to the right.

Use this validator for tap previews, committing a placement, and finding whether any legal anchor exists for an offer. Precompute each brick's distinct allowed rotations. Run fitting searches on cargo or offer actions, outside the SpriteKit frame loop. Test the 24 masks, corners versus edges, rotation at a wall, a fragmented hold, and a move or expansion with mounted cargo.

### 3. Implement daily offers, deliveries, and purchases

Put state-changing actions on **GameProgress**. Pass the current date, calendar context, reachable IDs, and a controllable random generator where required. Advance arrivals and reconcile the local day before validating an action. Persist the offer, rejection history, chosen final-reroll mode, rerolls spent, and claim status. Placing a brick and consuming the claim form one save. Delivery removes a specific cargo instance, increments its type count, and credits the displayed payout in one save. Buying an upgrade deducts its cost and advances the track together. Reject a stale action if its offer, brick, or expected upgrade level has already changed.

Drive the two random branches deterministically in tests. Cover a successful ordinary replacement that happens to fit, fit-aware selection with one legal alternative, and an empty fit-aware pool surviving a restart before a bay upgrade opens space. Also exercise midnight during placement, same-day relaunch after an unused brick claim, duplicate taps, payout rounding, caps, and insufficient funds.

### 4. Replace flight boost timing and add radar

Keep the fraction and ETA math in **Flight**, but remove the automatic 12-hour boost from **GameProgress.advance**. Add an explicit daily boost action and derive its availability from the local date, launch, and landing history. Record a flight's original departure system separately from its geometric origin so an in-flight reroute can change course while keeping the radar reference system. Switch **GameScene.departureSpeed** from visit bonuses to the purchased engine level. Update the flight readout and notification scheduling together after launch, boost, reroute, or landing. Remove the speed-boost reminder and clear requests and delivered notifications using its former identifier. Keep arrival notifications.

Calculate one radar result from the ship's position, surface distances, departure system, and radar level. Level 0 covers 500,000 km. Level 1 starts at 1.3 AU and extends to 105% of the closest other landable planet's distance when needed. The remaining levels use 2.3, 5.8, 10.5, 20.5, and 31 AU. Supply the same result to **ConsoleView** for the picker, **GameScene** for course validation and drawing, and the daily offer generator. Filter cached orbital trails before rendering them in **OrbitTrailLayer**. Refresh membership on status updates and radar changes, keeping orbital sampling on its existing daily schedule.

### 5. Connect the animated panel and play through the full loop

Extend **GameScene.Panel** and **showPanel** with cargo and upgrades. Keep **ConsoleView** as the panel container and implement the cargo grid and upgrade tracks. Selecting cargo enters move mode immediately. Fill purchased upgrade squares and bind the next square to the purchase action. The cargo chooser shows the actual footprint, allowed rotation, eligible anchors, remaining rerolls, address, and quoted payout. Buttons have individual hit targets so inventory, upgrades, and boost taps cannot trigger the readout's course action. Fit the largest grid on small phones with zoom or scrolling. Hide HUD actions with the existing map overview and preserve the pan threshold and double-tap camera return.

Deliver the Earth–Moon milestone first, then enable every catalog entry and price tier. Verify masked picker rows and accessibility text, a target crossing the radar boundary, buying a radar level while freight is pending, and landing while a cargo view is open. Build through the project’s command-line Xcode scheme. Run a seeded balance check for the selected 50% policy alongside the two [playtest baselines](brick-delivery-playtest.md). Check long-route missed claims and consecutive blocked days separately. Profile the map while the ship moves and the bay is open.
