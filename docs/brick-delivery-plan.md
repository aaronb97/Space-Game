# Brick delivery

A design draft for Space Game. Pack one brick each day, decide which deliveries belong on the same route, and spend the proceeds on a larger hold, a wider radar, or a faster ship.

## The first delivery

Start docked on Earth with **0 space money**, a **2-wide × 3-high** empty bay, a **500,000 km** radar, and a **50,000 km/h** base speed. Earth and the Moon are the two possible delivery addresses.

Set a course for the Moon. Once underway, draw a brick and tap a legal space to stow it. Deliver a Moon Brick on arrival for **18 space money** on its first delivery. An Earth Brick can ride along until the ship completes a later trip home, where its first delivery pays **15**. Either payout buys a first upgrade for **10**.

## Daily offers and rerolls

| Decision | Recommended launch rule |
|---|---|
| Where and when? | Draw, reroll, and place the daily brick only during an active flight. A destination is eligible if it is in radar range, accepts deliveries, and its brick can fit the empty bay. This includes the departure and arrival bodies. Delivery requires docking at the address. Cargo inspection, repacking, and upgrade purchases are available while docked. |
| How many draws? | Each local day allows one initial offer, two optional replacements, and one successful claim. Draw uniformly among eligible types. Each reroll excludes the current offer, preferring types unseen today. If no alternative exists, preserve the offer and reroll. A second starter reroll can return to the first type. |
| When is the final reroll fit-aware? | If both earlier offers had no legal placement when rejected, flip one fair coin for the second reroll. Heads draws from reachable alternatives that fit the current arrangement in any permitted orientation. Tails uses the ordinary pool. If either earlier offer could fit, use the ordinary pool. Save the coin result with the daily offer. If the selected pool has no alternative, preserve the offer, remaining reroll, and coin result for a later attempt that day. |
| What if the player lands mid-placement? | Advance the flight before validating each action. Landing pauses collection and preserves today's unused brick claim. Pause any pending offer on landing. Resume it on the next genuine flight that day, even if its address has since left range. The claim is consumed only on legal placement. Reroutes, restarts, and discards do not refresh the daily allowance. Unused offers and rerolls expire at the next local midnight. |
| What if the clock changes? | Persist the latest local day processed and the day's claim, offer, rejection history, and reroll count. Returning to a previous date grants no extra draw. A day with no eligible offer can be retried later in flight. |

## Half-cell cargo grid

- **Space and coordinates.** Use integer subcells for bay dimensions, brick masks, anchors, and all placement checks. The starter bay is 4 × 6 internally. Divide each dimension by two for the player-facing label, giving 2 × 3. An Earth Brick is 4 × 2 internally (2 × 1 on screen), and a Moon Brick is 1 × 2 (0.5 × 1 on screen).
- **Placement.** Show the footprint, mark one occupied anchor, and let the player rotate by 90° where allowed. Tapping a highlighted subcell places the anchor there. Check every occupied subcell against the bay bounds, overlaps, and contact rules. Cutouts are usable and the grid has no gravity. Keep full-unit grid lines prominent, show thinner half-unit lines, and provide room to zoom the grid or scroll at full touch size on smaller screens.
- **Wall contact.** A wall-mounted brick must share at least one half-unit edge with the named side of the bay. The floor and left wall stay anchored as the bay expands upward and rightward. Use those two sides for the launch catalog so purchases never invalidate mounted cargo.
- **Neighbor contact.** “No same type” prevents contact with another instance of that exact brick type. “Same type only” allows empty space or another instance of the same type along its edges. Check both pieces' rules whenever a placement or move creates contact. A half-unit edge counts and corner contact is allowed. None of these rules requires a neighbor, so delivering one brick never invalidates the rest.
- **Rearrange or discard.** Allow moving and rotating stored cargo anywhere the new footprint is legal. The original placement stays until the move succeeds and its cells are ignored when checking that move. Confirm a discard, which pays zero and doesn't count as a delivery.

## Delivery rewards

Each body gets a fixed base reward that generally rises with its typical distance from Earth. Tune moon rewards within each system for packing difficulty. The body's distance today and the distance of the current trip don't change the payout. This makes it viable to stay in an outer system and run local routes after traveling there.

- **First successful delivery of each type** pays its base reward plus **50%**, rounded to the nearest whole space money with halves rounded up.
- **Repeat deliveries decay per type.** For delivery number *n* starting at 2, pay the larger of **half the base reward rounded up** or **base × 0.85 raised to the power of (n − 1), rounded down**. Payouts taper to the floor and then stay there. The first-delivery bonus is separate from the decay calculation. Keep counts for the whole save with no daily reset.
- **Exchange one stored brick at a time.** Show the exact amount on the delivery action. When docked at the matching body, remove that instance, credit its payout, and increment its type’s count as one saved change. Visits, discards, and canceled actions leave counts alone. If several copies are delivered consecutively, recalculate after each one.

| Brick | Base | First | Second | Third | Fourth | Fifth | Minimum |
|---|---:|---:|---:|---:|---:|---:|---:|
| Earth Brick | 10 | 15 | 8 | 7 | 6 | 5 | 5 |
| Moon Brick | 12 | 18 | 10 | 8 | 7 | 6 | 6 |
| Mars Brick | 30 | 45 | 25 | 21 | 18 | 15 | 15 |
| Triton Brick | 165 | 248 | 140 | 119 | 101 | 86 | 83 |

## Flight panel and navigation

| Flight state | Controls |
|---|---|
| Docked, close-up | Show **Set a Course**. The brick collection action appears after launch. |
| Traveling, close-up | Put **Collect Brick** in the space normally occupied by **Set a Course**. Tapping the flight readout still opens the course picker. |
| In flight, daily brick already placed | Hide the collect action once the daily brick is placed. An unplaced offer keeps the action available. |
| Map overview | Hide the flight actions with the flight panel at the existing zoom threshold. Returning to the close-up restores the appropriate controls. |
| Cargo or Upgrades open | Show a cargo-crate icon at the upper left of the **panel itself**, with an upgrades icon immediately to its right. Use the same icon strip on the flight panel and both new screens. Each icon takes its own taps. A Back action returns to flight. The picker keeps its existing Cancel action. |

**Cargo** expands and moves up using the picker’s existing half-second panel transition. Give the grid the available width. Tapping a stored brick selects it for moving and shows its name, destination, and available actions. Light gray cells mark valid placement anchors. The trash icon opens the discard confirmation. The daily button opens the panel in placement mode with the offered brick, its destination, and **Reroll (2 left)**. Update the count after a successful reroll. Show the current delivery value and whether the first-delivery bonus applies when inspecting a brick. Scroll the details or panel content on small phones, and allow a larger grid view if the upgraded bay would make precise taps difficult.

**Upgrades** uses the same transition. Show the wallet and a row of squares for each upgrade track. Purchased squares fill in. Show the price inside the next square. Tapping it buys the upgrade. Opening either panel keeps the trip running. Closing a panel or canceling placement spends nothing.

## Upgrade economy

Start all three tracks at level 0. Use the same gently accelerating price ladder for each track, paid independently. Encode it as a lookup table so launch prices match the intended pacing exactly.

| New level | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Space money | 10 | 20 | 35 | 50 | 70 | 95 | 120 | 150 | 185 | 225 |

| Track | Proposed progression | Effect |
|---|---|---|
| Cargo bay | 2 × 3 → 3 × 4 → 4 × 5 → 5 × 6 → 6 × 7 → **7 × 8** at level 5. Total cost **185**. | Each purchase adds one full unit in each direction, or two subcells per axis. Grow upward and rightward. Existing cargo keeps its position. |
| Radar | Use the six-level distance ladder below. | Expands the map, legal courses, and the next draw or reroll. Show the count of newly reachable bodies before purchase. |
| Base engine | **50,000 × 1.5^level km/h**, capped at level 10. First values are 50,000 → 75,000 → 112,500 → 168,750 km/h. | Use the daily flight boost below. Permanent base speed comes only from engine upgrades. The new base speed applies to the next course, including a deliberate mid-flight reroute. |

Players can buy upgrades while docked or flying. Cargo and radar take effect immediately. The first Earth or Moon delivery funds one starter upgrade. First-delivery bonuses make exploring new routes attractive, while repeat payouts keep familiar routes viable. Show estimated travel time in the picker and compare long-route rewards with days in transit during playtests.

## Daily flight boost

Launch starts each flight at the purchased base speed and counts as its boost for that local calendar day. Show **Next boost in …** counting down to local midnight. If the flight continues into the next local day, the player may tap **Collect speed boost** once to double its current speed and halve its remaining flight time. A deliberate mid-flight change to a new course also starts at base speed and uses that date as the new launch day.

Landing before tapping forfeits the unused boost for the arrival date, including on a later launch that day. Resolve offline arrivals using the scheduled arrival timestamp. Brick collection has its own allowance: a player may place one daily brick as soon as a flight starts, including on a later flight if the claim is still unused. Missed boosts expire at midnight. Process arrival before accepting either action and reschedule the arrival notification after a boost.

After launch, a claim, or forfeiture, the next boost becomes available at local midnight during an active flight. Derive the boundary with the local calendar, including daylight-saving transitions. Refresh on foregrounding, time-zone changes, and midnight. Keep the latest launch, claim, or forfeiture day to prevent an extra claim when the clock moves back. The boost has its own tap target within the flight panel. Tapping the rest of the readout still opens the course picker.

## Radar and the map

Measure **3D distance from the ship to the nearest surface** of each destination, using the same calculation the course picker already uses. An inclusive radius makes the boundary predictable. Compute from the moving ship in flight and from its docked position on the surface after arrival. The game updates orbital centers once per local day and moves the ship between them during a trip.

| Radar level | Base range | Reach |
|---|---:|---|
| 0 | 500,000 km | From Earth, only the Moon is a travel destination. |
| 1 | 1.3 AU | If no other landable planet is within the base radius, extend the radius to **105% of the distance to the closest such planet**. All retained bodies inside that effective radius are detected normally. |
| 2 | 2.3 AU | More frequent Mars-system windows. |
| 3 | 5.8 AU | Jupiter's four delivery moons. |
| 4 | 10.5 AU | Saturn's seven delivery moons. |
| 5 | 20.5 AU | Uranus's five delivery moons. |
| 6 | 31 AU | Triton and the Neptunian system. This is the final radar purchase. |

For the level-1 guarantee, count Mercury, Venus, Earth, and Mars, excluding the planet of the current dock or departure system. Earth's proximity while docked on the Moon must not satisfy the guarantee. Moons, the Sun, and the four giants never satisfy it. In flight, keep the departure-system identity until landing and measure from the moving ship. A reroute retains that identity. The proposed 5% buffer is a distance margin that can also reveal nearby moons. Preview the count of newly reachable **delivery addresses** before purchase.

**Playable catalog.** Retain the four rocky planets and 20 delivery moons, including Earth's Moon and both Mars moons. These 24 bodies are the complete set of landable, selectable, brick-bearing destinations. Keep the Sun and all four giant planets (Jupiter, Saturn, Uranus, Neptune) as radar-filtered scene bodies and orbital parents. Omit them from the course picker and brick pool. Remove dwarf planets, their moons, other stars, asteroids, Brick World, the black hole, and all other unsupported objects from the active catalog, rendering, trails, picker, and draws.

**One radar result drives all three surfaces.** In the picker, each out-of-range landable row reads **???**, offers no Go action, and hides its name, color, type, radius, and exact distance from both the screen and accessibility labels. Put unidentified rows after reachable, distance-sorted rows. Revalidate range when the player presses Go. In the scene, omit each out-of-range body's sprite, label, and entire trail, even if its trail crosses the viewport or its parent is visible. In Cargo, keep the address on already-owned freight readable so the player knows what to wait for.

**A confirmed course completes.** If its target slips out of range, keep the flight, ETA, and named destination on the flight readout. Apply the normal hiding rule to the map and picker. A reroute always needs a currently reachable target. Refresh reachability on launch, foregrounding, a new orbital day, radar purchases, and while traveling. The existing one-second status update is sufficient for the moving-ship scan. Update the visible set only when membership changes to avoid rebuilding trails on every frame.

## Launch brick catalog

The **24 designs** cover the four rocky planets and 20 moons across the solar system. Display names follow **[Body] Brick**, with **Moon Brick** for Earth's Moon. Use stable IDs so display names can change without resetting delivery counts or invalidating save files.

Start with rectangles and small notches. Most bricks use at most one additional rule, and several moon bricks fill narrow gaps that larger ones leave behind. Dimensions are width × height in full units. Allow quarter-turns unless a row says **fixed**. Mirroring is unavailable. The diagrams show the default orientation.

![All 24 brick footprints in default orientation. Every small square is a half-unit subcell.](brick-footprints.svg)

### Earth, the Moon, and the inner planets

| Brick | Footprint | Base reward | Packing rule |
|---|---|---:|---|
| Earth Brick | 2 × 1 | 10 | Fixed horizontally |
| Moon Brick | 0.5 × 1 | 12 | Any legal placement |
| Mercury Brick | 1 × 2 | 20 | Touch the left wall |
| Venus Brick | 1.5 × 1.5 | 18 | Any legal placement |
| Mars Brick | 2.5 × 1.5 | 30 | Touch the floor |
| Phobos Brick | 1 × 0.5 | 26 | Any legal placement |
| Deimos Brick | 0.5 × 1.5 | 26 | Fixed upright |

### The Jovian system

| Brick | Footprint | Base reward | Packing rule |
|---|---|---:|---|
| Io Brick | 1 × 1.5 | 50 | No same type |
| Europa Brick | 1 × 1 | 52 | Same type only |
| Ganymede Brick | 2 × 2 | 56 | Any legal placement |
| Callisto Brick | 1.5 × 1 | 54 | Touch the left wall |

### The Saturnian system

| Brick | Footprint | Base reward | Packing rule |
|---|---|---:|---|
| Mimas Brick | 0.5 × 0.5 | 76 | Any legal placement |
| Enceladus Brick | 0.5 × 1.5 | 78 | Touch the left wall |
| Tethys Brick | 1.5 × 1 | 80 | Any legal placement |
| Dione Brick | 1.5 × 1.5 | 80 | No same type |
| Rhea Brick | 2 × 1 | 82 | Same type only |
| Titan Brick | 2.5 × 2 | 86 | Touch the floor |
| Iapetus Brick | 2 × 0.5 | 80 | Fixed horizontally |

### The Uranian system

| Brick | Footprint | Base reward | Packing rule |
|---|---|---:|---|
| Miranda Brick | 1.5 × 1.5 | 112 | Touch the left wall |
| Ariel Brick | 1.5 × 1 | 114 | No same type |
| Umbriel Brick | 2 × 1.5 | 114 | Same type only |
| Titania Brick | 2.5 × 1.5 | 122 | Touch the floor |
| Oberon Brick | 2.5 × 1.5 | 120 | Any legal placement |

### The Neptunian system

| Brick | Footprint | Base reward | Packing rule |
|---|---|---:|---|
| Triton Brick | 2.5 × 2 | 165 | Touch the floor |

## Implementation and acceptance checks

The [code implementation plan](brick-delivery-implementation.md) maps the features to Swift files and orders the work.

1. Separate orbital parents from landable destinations and test all 24 addresses and five scenery bodies. Start a new game docked on Earth when the current save key is absent. Verify that saves written by this build restore the player’s trip and cargo on relaunch. Replace the unreachable 47-visit cosmetic threshold with visits to all 24 landable bodies.
2. Test the Earth–Moon round trip, an offer paused by arrival, launch on the same day, storage after a legal tap, midnight rollover, and one global claim through reroutes. Verify the final reroll against rotation, mounting and neighbor rules, an alternative that fits only after repacking, a full bay, and two declined but placeable offers.
3. Test independent brick and boost claims, launch-day countdown and first manual boost after midnight, a landing before boosting followed by a same-day flight with an unused brick claim, an offline landing processed the following day, consecutive claims either side of midnight, daylight-saving changes, clock rollback, expired flights and rescheduled notifications.
4. Validate docking-only exchanges, per-type payout decay, cargo expansion, radar fallback from Earth and the Moon during a closed window, map filtering and trail performance. Remove purchases beyond radar level 6. Run the routes and capacity checks in the [balance playtest](brick-delivery-playtest.md).
