# Boost and brick collection intervals

**Keep the speed boost at once per local calendar day and offer a brick every 12 elapsed hours.** The [game’s design goal](../README.md) is a long-form strategy puzzle. An extra freight offer asks the player to commit scarce space to a destination. On an ordinary flight the player intends to finish, an available boost is usually an easy choice. The earlier eight-hour boost recommendation gave more weight to making each check-in productive.

### What changes over 90 days

These are mean gross earnings per player with twelve-hour bricks throughout. All 4,320 campaigns in the 90-day comparison used the same routing and packing policy. Each comparison cell covered six orbital starts and 12 seeds per start.

| Boost | Once per day | Flexible morning and evening | Exactly 07:00, 15:00 and 23:00 |
|---|---:|---:|---:|
| **Calendar daily** | **444** | **564** | **664** |
| 12 h | 444 | 658 | 949 |
| 8 h | 444 | 979 | 1,622 |

With daily boosts, the three-visit schedule earned 1.5 times as much as the once-daily schedule. Eight-hour boosts widened that to 3.7 times. The twelve-hour boost was sensitive to attendance as well. Players returning at exactly 08:00 and 20:00 earned 1,352, compared with 658 for the morning/evening group with one hour of variation and 10% of visits missed. A calendar-day boost lets a player choose when to visit each day.

Twelve-hour bricks still give a second visit a purpose. With daily boosts, the flexible morning/evening group averaged 49 deliveries in 90 days, up from 42 with daily bricks. The cost was cargo congestion. With daily, twelve-hour and eight-hour bricks, respectively, 40%, 44% and 55% of visits with an offer ended without a legal fit. The simulated player took the first brick that fit. A playtest can establish whether players find it worthwhile to pass on a poor destination or save space for a later offer.

## What happens on a visit

A fresh player launches from Earth at 50,000 km/h with a 4 × 6 half-cell bay and zero rerolls. The launch makes a brick available immediately. The initial draw excludes addresses within 30 minutes at base engine speed, so the first Earth–Moon trip offers a Moon Brick. The flight takes roughly 7½ hours. On the next visit the player docks, delivers the brick for 10, and can buy radar level 1. That purchase opens the first interplanetary route. A boost can do little for the opening hop and a great deal for that next trip.

On longer flights, the base boost doubles current speed and halves the **remaining** ETA. Consecutive boosts compound. Orbital direction, engine and boost upgrades, and specific cargo can change the result. At a dock, the player can sell only matching freight. Repeat payouts fall toward half the base reward. A faster trip frees cargo space sooner, earns the next upgrade sooner, and gives the next offer a different set of reachable addresses.

The live rules give independent allowances per local calendar day. Setting a course spends that date’s boost opportunity. Another date can open a boost minutes after launch, and landing uses the arrival date’s opportunity. The proposed freight timer measures elapsed time. A brick can be drawn on the first launch. Loading it or choosing Skip starts the twelve-hour wait across subsequent flights. An unresolved offer can be revisited until its interval expires. A missed window leaves one action ready. For the boost alternatives below, the elapsed wait begins when the player sets a course or taps a boost.

## Results

The main experiment ran **11,520 thirty-day campaigns** covering all 16 independent pairings of calendar daily, 12, 10 and 8 hours, five attendance patterns, six orbital start dates and 24 seeds per date. Each timer pairing saw the same attendance and per-visit random seeds. The following rows use morning and evening visits centered on 08:00 and 20:00, each varying by up to an hour with a 10% chance of being missed.

| Boost | Brick | First interplanetary flight, median hours | Deliveries per player | Gross earnings | Upgrades bought | Idle visits | Offers that failed to fit |
|---|---|---:|---:|---:|---:|---:|---:|
| Calendar daily | Calendar daily | 136.0 | 12.0 | 124.6 | 6.6 | 38.5% | 33.7% |
| **Calendar daily** | **12 h** | **134.0** | **14.0** | **141.4** | **7.0** | **24.5%** | **37.6%** |
| 12 h | 12 h | 121.8 | 15.4 | 157.2 | 7.3 | 28.3% | 34.0% |
| 12 h | 8 h | 118.3 | 17.9 | 173.5 | 7.6 | 15.4% | 48.2% |
| 8 h | Calendar daily | 89.5 | 16.3 | 174.6 | 7.7 | 0.0% | 20.6% |
| 8 h | 12 h | 87.6 | 18.8 | 199.7 | 7.9 | 0.0% | 24.4% |
| 8 h | 8 h | 85.7 | 22.4 | 232.2 | 8.1 | 0.0% | 39.3% |

**Boost timing.** With bricks at twelve hours, an eight-hour boost cut the first crossing by 34 hours compared with a twelve-hour boost for flexible morning/evening players. Their idle visits fell from 28.3% to zero. A ten-hour boost worked equally well for that schedule because even the closest pair of visits was ten hours apart. For visits around 09:00 and 18:00, the distinction mattered. Ten-hour boosts left 36.9% of visits idle and the first crossing took 137.1 hours. Eight-hour boosts reduced those figures to 2.3% and 92.5 hours.

**Brick timing.** Holding boosts at eight hours, changing bricks from daily to twelve hours added 2.5 deliveries per flexible twice-daily player per month. Going from twelve to eight added another 3.6, but the share of offer visits ending without a legal fit rose from 24.4% to 39.3%. Among players checking exactly three times a day, it rose from 21.7% to 45.2%. Ten-hour bricks produced the same congestion as eight-hour bricks for the flexible 08:00/20:00 group. Twelve hours keeps a second freight opportunity available while leaving room for a visit spent advancing the ship.

### Who progresses faster?

| Player schedule | Gross earnings, daily/daily → 8 h/12 h | Distinct docks reached, daily/daily → 8 h/12 h |
|---|---:|---:|
| Once around 19:00, ±45 min, 10% missed | 102 → 102 | 4.3 → 4.3 |
| Twice at exactly 08:00 and 20:00 | 130 → 263 | 5.1 → 6.8 |
| Twice around 08:00 and 20:00, ±60 min, 10% missed | 125 → 200 | 4.9 → 6.2 |
| Twice around 09:00 and 18:00, ±45 min, 10% missed | 122 → 174 | 4.9 → 5.9 |
| Three times at exactly 07:00, 15:00 and 23:00 | 139 → 324 | 5.2 → 8.2 |

All 144 once-daily campaigns matched their paired baseline. For the flexible 08:00/20:00 group, 140 of 144 campaigns earned more under 8 h/12 h. Mean gains ranged from 68 to 83 across the six starting dates. The central 80% of gross earnings was 156–256 under 8 h/12 h and 79–171 under the daily baseline.

With eight-hour boosts and twelve-hour bricks, the exact three-visit schedule earned **3.2×** the once-daily schedule over 30 days, up from **1.4×** with the live rules. The advantage grows with reinvestment. In the 90-day check, flexible 08:00/20:00 players averaged 63 deliveries, 979 gross and 18.6 upgrades under 8 h/12 h, versus 42, 499 and 13.4 under daily/daily. Eight-hour bricks pushed gross higher again to 1,151 and fit failures to 40.0%, versus 27.4% with twelve-hour bricks.

Route choice also matters. In a separate 30-day Earth–Moon shuttle with an unupgraded ship, flexible 08:00/20:00 players collected **zero boosts** at every tested boost interval. The short flights usually ended before the next visit. Holding everything else fixed, daily, twelve-hour and eight-hour bricks yielded 29.3, 35.5 and 52.5 deliveries respectively. Freight alone can accelerate that local economy.

## Reproduce and change the experiment

From the repository root on macOS, use Python 3 and Apple's Swift compiler. The runner compiles the game's orbital, radar, flight, cargo, delivery and upgrade code into a temporary CLI. Each campaign starts with a fresh in-memory save. The shipped app uses its existing calendar-day settings.

```sh
python3 tools/balance/run.py --check
python3 tools/balance/run.py --raw /tmp/campaigns.csv > /tmp/balance.csv
python3 tools/balance/run.py --override '{"boostIntervals":[8,10,12],"brickIntervals":[12],"boostBonusScale":0.75}'
python3 tools/balance/run.py --override '{"days":90,"trialsPerStart":12,"boostIntervals":["daily",12,10,8],"brickIntervals":["daily",12,8]}'
python3 tools/balance/run.py --override '{"routePolicy":"shuttle","purchaseOrder":[],"trialsPerStart":4,"boostIntervals":["daily",10,8],"brickIntervals":["daily",12,8]}'
```

The [experiment configuration](../tools/balance/experiment.json) controls both interval lists independently. `"daily"` uses local midnight and a number specifies elapsed hours, so `24` tests a rolling 24-hour wait. `engineScale` scales base engine speed and its initial-offer distance threshold. `boostBonusScale` scales the upgrade-derived boost bonus before cargo modifiers. At level zero with ordinary cargo, a scale of 0.75 gives a 1.75× boost. The same file sets the calendar starts, trial count, seed, horizon, check-in hours, jitter, missed-visit probability, routing policy and purchase priority. Use `--config path/to/experiment.json` to keep a named variant.

The [full 30-day results](../tools/balance/results.csv) include every pairing. Counts and money are per-campaign means. Gross includes actual sales before upgrades. Docks include Earth. An idle visit has no launch, sale, purchase, successful brick claim or boost. Fit failures count visits with an actual offer and no legal placement after available rerolls, divided by all visits with an offer. A pending offer can count again on a later visit. First-crossing time measures launch to physical arrival on the first trip between planetary systems, among crossings completed by cutoff. Every main-study campaign completed one. Earnings require an attended visit to unload.

**Model assumptions.** Players choose a course before drawing. They prioritize reachable docks by the total quoted payout aboard, then unexplored destinations, then shortest ETA. They buy the configured upgrades as funds allow, take every available boost, and pack the first legal placement of the first fitting offer. They reroll only unplaceable offers. They keep cargo until delivery or in-game loss and complete each course. Position, visibility, time-limited bricks, and shelf life use the actual simulated date. The simulator fixes the local clock to UTC for reproducibility. Attendance, packing strategy and purchase priority are assumptions. The experiment measures progression and opportunities to act. Enjoyment and willingness to return still need player observation.
