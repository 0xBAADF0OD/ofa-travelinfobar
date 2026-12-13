# Travel Infobar

The next two boats, zeppelins, airships and the Deeprun Tram on the info bar: destination and time left.

## What it shows

`Auberdine 0:41   Menethil Harbor 2:05`

- Your continent only.
- Your faction and neutral paths only.
- Shows nearest 2 by default.

The time is green while the vessel waits at the dock, gray while it is underway; the tooltip says the same in words
(`leaves in` / `arrives in`). A click opens the world map on the destination.

## How it works

Each line is a loop. `Data.lua` gives its `period` in seconds and one `{arrive, depart}` window per dock inside that loop, so
the whole schedule is arithmetic on the server clock - nothing has to be measured or synced first.

1. `now` (`GetServerTime`) is folded into one wrap of the millisecond counter the vessels follow (2^32 ms ~ 49.7 days), then
   taken modulo the line's `period`. That is `t`, the position in the loop; every client lands on the same one.
2. For the boarding dock, `into = (t - arrive) mod period` says how far past the start of its window we are, and
   `stay = depart - arrive` how long the vessel waits there.
   - `into <= stay` - still at the dock: green `leaves in` shows `stay - into`.
   - otherwise - underway: gray `arrives in` shows `(arrive - t) mod period`, the time until it is back.
     Either way the entry carries the moment of its next real departure (`stay + (arrive - t) mod period`), which is what lets
     lines to the same destination be compared with each other.
3. Which stops are asked: your continent, your faction and neutral only, nearest first by squared distance in world yards
   (`C_Map.GetWorldPosFromMapPos`; on the player's own map the percent positions are enough, with no measurement at all the
   rows keep their order). The nearest stop fills the line first, its destinations by soonest departure, the three next stops
   only add destinations still missing. A destination reached from two docks, or by both tram tracks, shows once with its
   shortest wait.

Worked example, Menethil Harbor -> Auberdine (`MH_AU`, `period` 486.20714, window 43.526 -> 103.526):

| `t` (seconds into the loop) | shown | from |
|---|---|---|
| 77 | `Auberdine 0:27` green | `into` 33.474 of a 60 s stay |
| 154 | `Auberdine 6:16` gray | `(43.526 - 154) mod 486.20714` = 375.7 |

With OneForAll loaded its own `FLT.TransportTime` answers first, so its map pins and this band read one number; the steps
above are the fallback. `q` on each line is that estimate's error budget in seconds (up to 25 s on the newer crossings), and
the tooltip prints the largest of the lines shown.

## With OneForAll

The element joins OneForAll's info bar: right-click the band > **Other addons** > "Travel times". OneForAll's own options
(size, color, how long the band stays open) apply.

## Without OneForAll

The addon draws its own band at the top of the screen. Drag it where you want; its position is kept.

## Commands

    /travelinfo            state
    /travelinfo on | off
    /travelinfo 1 | 2 | 3  how many stops to show

## Files

| File | Contains |
|---|---|
| `TravelInfobar.lua` | nearest search, vessel loops, info bar element, own band |
| `Data.lua` | loops per line, dock-to-destination entries, position of every dock |

Schedules come from Azeroth Tripview 1.16.3 by Cloverdev (GPL-3.0), whose tables are generated from Blizzard's
`TaxiPathNode`; dock positions follow OneForAll's landmark list. Both regenerate on their own, so a client update only means
running the numbers again.

License: GPL-3.0-or-later.
