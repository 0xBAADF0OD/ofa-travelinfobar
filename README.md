# Travel Infobar

The next two boats, zeppelins, airships and the Deeprun Tram on the info bar: destination and time left.

## What it shows

`Auberdine 0:41   Menethil Harbor 2:05`

- Your continent only.
- Your faction only; neutral docks stay.
- Nearest dock first, each destination once with its shortest wait.

The time is green while the vessel waits at the dock, gray while it is underway; the tooltip says the same in words
(`leaves in` / `arrives in`). A click opens the world map on the destination.

Times come from the vessel loops and the server's millisecond counter, so nothing has to be measured or synced first. A line
is about `q` seconds off at worst (up to 25 s on the newer crossings).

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
