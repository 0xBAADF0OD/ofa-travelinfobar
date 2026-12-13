# Travel Infobar

The next two boats, zeppelins, airships and the Deeprun Tram, on the info bar: the destination and how long it is until
it leaves.

## What it shows

`Auberdine 0:41   Menethil Harbor 2:05`

- **Your continent only.** The stops of the other continent never come up, however close they look on the map.
- **Your faction.** A dock of the other faction (the Auberdine boats for a Horde character in Felwood) is dropped without
  a word; the neutral ones stay.
- **Nearest stop first.** The stop you are closest to fills the line, with its own destinations by soonest departure; the other
  stops only add what is still missing. A destination two lines serve - both tracks of the Deeprun Tram, or Auberdine from
  Menethil and from Stormwind - appears once, with the shorter wait.
- **Two colours.** The time is green while the vessel lies at the dock and waits, grey while it is still on its way — the
  tooltip says it in words as well (`leaves in` / `arrives in`) and names the largest error the estimate can carry.
- A click opens the world map on the destination.

Times come from the loops of the vessels: each one follows the server's millisecond counter, so nothing has to be measured
first. A line is about `q` seconds off at worst (up to 25 s on the newer crossings).

## With OneForAll

The element joins OneForAll's info bar: right-click the band > **Other addons** > "Travel times". OneForAll's own options
(size, colour, how long the band stays open) apply.

## Without OneForAll

The addon draws a small band of its own at the top of the screen. Drag it where you want; its place is kept.

## Commands

    /travelinfo            state
    /travelinfo on | off
    /travelinfo 1 | 2 | 3  how many stops to show

## Files

| File | What is in it |
|---|---|
| `TravelInfobar.lua` | the nearest search, the vessel loops, the element and the own band |
| `Data.lua` | the loops of each line, which dock of it serves which destination, and the position of every dock |

Data: the schedules are from Azeroth Tripview 1.16.3 by Cloverdev (GPL-3.0), whose tables come from Blizzard's
`TaxiPathNode`; the dock positions follow OneForAll's landmark list. Both are generated from, so a client update only means
running the numbers again.

License: GPL-3.0-or-later.
