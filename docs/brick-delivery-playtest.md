# Brick delivery playtest — revised flight rules

The simulation uses the [24-brick catalog and design rules](brick-delivery-plan.md). It models one daily brick and at most one manually collected daily speed boost after the launch date, both available only in flight. Landing forfeits any unused boost for the local arrival date. An unused brick claim remains available on a later flight that same day. Every simulated leg reaches a different landable body before the next course is set. Returning home after completing a delivery is allowed. Starting a trip to claim an offer and immediately turning back is excluded.

## A first trip

On November 27, 2026, launch from Earth for the Moon. The pool contains two addresses, so the initial draw or first reroll can guarantee a Moon Brick. Pack it immediately. Launch starts the trip at **50,000 km/h**, and a local-noon departure lands about **7.51 hours** later. The boost countdown points to midnight throughout this flight. Cashing in the Moon Brick earns **18**, enough for radar 1 or a cargo expansion with 8 left. A second genuine flight the same day can use the ship and unload cargo, but the brick and boost allowances reopen at local midnight.

For the explorer below, the next check-in is at the Moon. The player buys radar 1, commits to a reachable body in the Mars system, then draws while traveling. The draw can supply freight for that destination, a nearby moon, or a later leg. This ordering matters: players choose a route before seeing a new offer.

## Thirty-day economy

Each policy ran with 1,000 seeded offer sequences from November 27, 2026. Earnings are gross before any purchases. The interval covers the 10th through 90th percentiles. Deliveries are credited at the next check-in after landing, so day 30's cargo may still be aboard at cutoff.

| Policy | Median gross | Interval | Mean bricks collected | Mean bricks delivered |
|---|---:|---:|---:|---:|
| Remain docked on Earth | 0 | 0–0 | 0 | 0 |
| Earth–Moon shuttle, new save | 195 | 195–195 | 30.0 | 29.0 |
| Radar-first expedition, new save | 462 | 434–488 | 25.8 | 24.2 |
| Established Saturn moon routes | 1,707.5 | 1,544–1,831 | 25.6 | 23.1 |

**Policies.** The shuttle accepts freight for the opposite dock and completes each leg. The explorer starts with the same lunar delivery, buys radar 1, then seeks Mars, Phobos, and Deimos. It accepts freight for that group. If the system is unreachable and the ship needs a route, it targets other reachable rocky planets. The Saturn player starts on **Mimas**, with radar 4, a 3 × 4 bay and unused first-delivery bonuses, and works the seven moon addresses. When choosing within a group, players prioritize the address with the most cargo aboard, then the nearest. The Saturn numbers describe an established player and exclude the cost and time of getting there.

**Sensitivity to starting date.** I repeated the expedition across 12 starts spaced 30 days apart, with 100 seeds per start. Thirty-day median gross ranged from **106 to 486**. The radar guarantee supplies somewhere to go. Fleet earnings still depend on whether it opens a single long haul or a system with several short delivery routes. Saturn's seven moon first-delivery bonuses total **843**. Radar now tops out at level 6 and costs **280** in total, so later income is primarily useful for engines and cargo.

## When does the bay fill?

**On a fresh Earth–Mars haul, budget about six collection days for the starter bay.** On the Earth–Moon shuttle the ship can unload every day. To distinguish those experiences, I tested both continuous campaigns with cargo carried between stops and individual hauls starting empty.

A bay is **full for current offers** when *no* radar-eligible brick type has a legal placement in the current arrangement, using any permitted rotation. There may be empty subcells. I checked after each day's placement or pass, before unloading. Day 1 is launch day. A **missed claim** is a day when all offers fail to fit. It can happen with space available, and a bay that fills on the last successful claim can land without missing a claim. Both variants get the same initial draw and two rerolls in principle. Only the final draw changes when the first two offers physically cannot fit. Fit-aware uses a fitting alternative whenever one exists.

### Typical legs with cargo carried between stops

Percentages are per flight. Timing is the **mean first full day among flights that filled**. Each policy was run in both modes across 880 campaigns (11 start dates spaced 30 days apart, 80 offer seeds per date). We followed every leg begun in each 30-day window through landing.

| Policy and bay | Average collection days per leg | Ordinary: flights filling / mean day | Fit-aware: flights filling / mean day |
|---|---:|---:|---:|
| Earth–Moon shuttle, 2 × 3 | 1.0 | 0% / — | 0% / — |
| Radar-first explorer, all legs, 2 × 3 | 1.6 | 6.6% / day 3.4 | 7.1% / day 3.5 |
| ↳ Within the same planetary system | 1.0 | 0.3% / day 1 | 0.3% / day 1 |
| ↳ Between planetary systems | 7.2 | 63.5% / day 3.5 | 68.1% / day 3.7 |
| Same explorer with 3 × 4 bay, all legs | 1.6 | 2.6% / day 4.3 | 2.6% / day 4.3 |
| ↳ Between planetary systems | 7.1 | 25.7% / day 4.3 | 25.7% / day 4.3 |
| Established Saturn moon courier, 3 × 4 | 1.4 | 0% / — | 0% / — |

Of 16,800 starter explorer legs per variant, **90% were local hops**. At the player level, **56.7% ordinary / 61.5% fit-aware** of starter explorer campaigns had at least one flight fill. With the expanded bay, **17.2%** did in either mode. The expanded explorer starts with that capacity for comparison. These are results for particular simulated play styles, not a forecast of the actual mix of player trips.

### How long an empty bay lasts on a dedicated haul

These players keep the first piece that fits regardless of its delivery address, continuing until they land. Each paired trial uses the same departure date and daily random numbers. Flights launch at noon at base speed, can collect a brick immediately, then claim available boosts at subsequent daily check-ins. I sampled every tenth day over 350 days starting November 27, 2026, taking only reachable launch dates. This gave 19 dates for Earth–Mars and 35 for Earth–Mimas, with 80 offer sequences per date per variant. These are tests of a single haul without interim unloading.

| Route and bay | Mean claim opportunities | Ordinary: filled by landing / mean day if full | Fit-aware: filled by landing / mean day if full | Mean missed claims, ordinary → fit-aware |
|---|---:|---:|---:|---:|
| Earth → Moon, 2 × 3 | 1.0 | 0% / — | 0% / — | 0 → 0 |
| Mimas → Titan, 3 × 4 | 1.8 | 0% / — | 0% / — | 0 → 0 |
| Earth → Mars, 2 × 3 | 7.4 | 70.7% / day 6.2 | 81.0% / day 6.0 | 1.35 → 1.18 |
| Earth → Mars, 3 × 4 | 7.4 | 0.7% / day 7.1 | 0.8% / day 7.2 | 0.04 → <0.01 |
| Earth → Mimas, 2 × 3 | 11.0 | 49.8% / day 7.9 | 99.8% / day 6.5 | 5.29 → 4.53 |
| Earth → Mimas, 3 × 4 | 11.0 | 5.2% / day 10.1 | 40.4% / day 10.0 | 2.12 → 0.40 |

**Starter Earth–Mars timeline.** Each column includes every flight that had filled by the indicated collection day, even if it subsequently landed.

| Filled by | Day 3 | Day 5 | Day 6 | Day 7 | Landing |
|---|---:|---:|---:|---:|---:|
| Ordinary | 5% | 12% | 42% | 62% | 71% |
| Fit-aware | 5% | 16% | 66% | 71% | 81% |

On this route, **38%** of ordinary starter bays and **44%** of fit-aware starter bays literally occupied every subcell before landing. The larger percentages above also include unusable gaps. Different cargo at departure, deliberate repacking, engine upgrades, or fewer daily check-ins can change the timing.

### What the final reroll buys

On the empty starter Mars haul, fit-aware recovered **0.17 claims per trip** on average. The chance of missing two consecutive claims actually rose from **28.9% to 33.6%** as the bay filled earlier. Buying cargo level 1 reduced average missed claims to 0.04 even with ordinary rerolls.

On the expanded Earth–Mimas haul, fit-aware recovered **1.72 claims per trip**. With ordinary draws, **2.07 of the 2.12 missed claims per trip** happened while at least one reachable type could still fit. With fit-aware, those unlucky misses disappeared and the remaining 0.40 misses were capacity failures. The chance of two consecutive misses fell from **47.8% to 11.4%**. Radar 4 had access to small outer-system pieces that could still fit a tight gap, even when three ordinary offers missed them.

**Selected design.** Give the final reroll a 50% chance of being fit-aware when both previous offers were unplaceable. The tables measure the ordinary and always-fit-aware variants as comparison points. A mixed policy can change what the player packs on subsequent days, so its outcomes require their own simulation. See the [implementation plan](brick-delivery-implementation.md) for the selection and retry rules.

### Selected 50% rule

The implementation uses one fair coin on the final reroll after two physically unplaceable offers. I reran the empty-bay haul scenarios with the same departure dates and ordinary offer draws plus an independent seeded coin per day.

| Route and bay | Filled by landing | Mean missed claims | Chance of two consecutive missed claims |
|---|---:|---:|---:|
| Earth → Mars, 2 × 3 | 76.8% | 1.26 | 29.3% |
| Earth → Mars, 3 × 4 | 0.7% | 0.02 | 0% observed |
| Earth → Mimas, 2 × 3 | 91.9% | 4.64 | 91.0% |
| Earth → Mimas, 3 × 4 | 19.4% | 1.23 | 21.1% |

## Level-1 radar guarantee

I checked the effective radius on **365 daily orbital snapshots from November 27, 2026 through November 26, 2027**, from both Earth and the Moon. At both docks, the base radius of 1.3 AU missed all three external rocky planets on **31 days**. Using **105% of the nearest qualifying planet's distance** on those days gave **365 of 365 days** with at least one external landable planet in range. From Earth the extended radius ranged from **1.368 to 1.452 AU**. Over the full year, Mercury was reachable on 307 days, Venus on 128 and Mars on 183. These counts overlap.

## Boost timing and remaining playtest questions

With a 50,000 km/h launch and manual boosts at daily noon check-ins beginning the next day, the November 27 Earth–Mars trip took **172.5 hours (7.2 days)**. Earth–Mimas took **241.9 hours (10.1 days)**. A player who misses a day forfeits that day's acceleration. For a flight already past its launch date, the calendar rule permits consecutive boosts shortly before and after midnight on separate dates. The displayed ETA should use the already claimed speed and refresh immediately when the next boost is tapped.

- **Short flights can end before the next login.** Put the brick action within reach immediately after launch and show the countdown separately. A player who leaves the app right after selecting a short course may return docked, having missed that flight's collection window.
- **Three-day cargo droughts remain possible in the starter bay.** Show whether any reachable type fits the current arrangement before spending the last reroll. Track physical failures separately from players declining a brick they could pack.
- **Keep measuring income per system.** The outer moons still earn strongly through short completed deliveries. After the first-delivery bonuses are spent, compare engine purchase cadence and the share of players who leave a profitable moon system.

**Model boundaries.** Daily positions come from the project's OrbitCatalog. Only the 24 landable addresses enter course and draw pools. Flight distance uses a fixed reference point on the departure surface. On long legs the model interpolates ship position against the daily moving endpoints and recomputes radar. It assumes one session at local noon each day and a manual boost as soon as eligible. Every flight starts at base speed and can first boost on a subsequent calendar date while still underway. It uses the illustrated half-cell masks, allowed rotations, mounting sides, and symmetric neighbor restrictions. Players take a deterministic low-in-the-bay legal placement and keep it until delivery. No automatic optimal repacking, discards, missed sessions, or purchases beyond the stated starting conditions and explorer's radar 1 are modeled. Offer seeds vary the draws, not the orbital positions or the player's policy.
