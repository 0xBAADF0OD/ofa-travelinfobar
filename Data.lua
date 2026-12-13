local _, T = ...

-- Travel data, kept in one file so it can be regenerated on its own.
-- The loops of the boats, zeppelins, airships and the Deeprun Tram: from Azeroth Tripview 1.16.3 by Cloverdev (GPL-3.0; its data
-- is generated from Blizzard's TaxiPathNode table, client build 1.60.1.70790) - the same table OneForAll ships (Data/TransportTimes.lua).
-- The dock positions: OneForAll's landmark list (QuestieDB for the masters, our own positions for the docks).
--
-- routes: per line "period" = the loop in seconds, "q" = how many seconds the server clock can be off, then one entry per dock
--   of that line { arrive, depart } in seconds into the loop.
-- at: ["<dock mapID>:<destination>"] = { map = the map the destination is on, { route, dock } for every line that serves it }.
--   Several lines to one destination (the tram's two tracks) are all there; the addon takes the one that leaves first.
-- DOCKS: { mapID, x, y, sides, destination, ... } in percent; sides "A", "H" or "AH" for the factions that board there.

T.TRANSPORT = {
  routes = {
    MH_TH = { period = 329.31492, q = 4, { 54.307, 114.307 }, { 217.990, 277.990 } },
    MH_AU = { period = 486.20714, q = 4, { 43.526, 103.526 }, { 245.665, 305.665 }, { 390.266, 450.266 } },
    RT_AU = { period = 316.10283, q = 4, { 42.033, 102.033 }, { 206.286, 266.286 } },
    SW_AU = { period = 246.63489, q = 4, { 34.394, 94.394 }, { 161.662, 221.662 } },
    FM_FC = { period = 317.04420, q = 10, { 287.040, 30.000 }, { 90.108, 150.108 } },
    ZI_DA = { period = 358.81310, q = 25, { 85.155, 145.155 }, { 252.768, 312.768 } },
    RA_BB = { period = 350.82235, q = 4, { 66.858, 126.858 }, { 233.731, 293.731 } },
    RG_TA = { period = 271.03630, q = 25, { 37.910, 97.910 }, { 174.382, 234.382 } },
    OG_UC = { period = 356.28720, q = 10, { 49.775, 109.775 }, { 240.694, 300.694 } },
    OG_GG = { period = 303.46620, q = 10, { 38.559, 98.559 }, { 203.577, 263.577 } },
    UC_GG = { period = 335.29720, q = 10, { 53.877, 113.877 }, { 233.155, 293.155 } },
    ZI_MU = { period = 346.75970, q = 25, { 78.518, 138.518 }, { 241.910, 271.910 } },
    TRAM_N = { period = 143.33300, q = 2, { 59.067, 71.167 }, { 129.800, 0.000 } },
    TRAM_S = { period = 143.33300, q = 2, { 59.067, 71.167 }, { 129.800, 0.000 } },
  },
  at = {
    ["1411:Grom'gol, Stranglethorn Vale"] = { map = 1434, { "OG_GG", 2 } },
    ["1411:Undercity"] = { map = 1420, { "OG_UC", 1 } },
    ["1412:Valanaar, Zephras Isle"] = { map = 2665, { "ZI_MU", 1 } },
    ["1413:Booty Bay, Stranglethorn Vale"] = { map = 1434, { "RA_BB", 1 } },
    ["1416:Valanaar, Zephras Isle"] = { map = 2665, { "ZI_DA", 1 } },
    ["1420:Grom'gol, Stranglethorn Vale"] = { map = 1434, { "UC_GG", 2 } },
    ["1420:Orgrimmar"] = { map = 1411, { "OG_UC", 2 } },
    ["1424:Auberdine, Darkshore"] = { map = 1439, { "MH_AU", 2 } },
    ["1424:Menethil Harbor, Wetlands"] = { map = 1437, { "MH_AU", 2 } },
    ["1434:Orgrimmar"] = { map = 1411, { "OG_GG", 1 } },
    ["1434:Ratchet, The Barrens"] = { map = 1413, { "RA_BB", 2 } },
    ["1434:Undercity"] = { map = 1420, { "UC_GG", 1 } },
    ["1437:Auberdine, Darkshore"] = { map = 1439, { "MH_AU", 1 } },
    ["1437:Southshore, Hillsbrad Foothills"] = { map = 1424, { "MH_AU", 1 } },
    ["1437:Theramore Isle, Dustwallow Marsh"] = { map = 1445, { "MH_TH", 1 } },
    ["1438:Auberdine, Darkshore"] = { map = 1439, { "RT_AU", 1 } },
    ["1439:Menethil Harbor, Wetlands"] = { map = 1437, { "MH_AU", 3 } },
    ["1439:Rut'theran Village, Teldrassil"] = { map = 1438, { "RT_AU", 2 } },
    ["1439:Southshore, Hillsbrad Foothills"] = { map = 1424, { "MH_AU", 3 } },
    ["1439:Stormwind Harbor, Stormwind City"] = { map = 1453, { "SW_AU", 1 } },
    ["1444:Feathermoon Stronghold, Feralas"] = { map = 1444, { "FM_FC", 2 } },
    ["1444:Forgotten Coast, Feralas"] = { map = 1444, { "FM_FC", 1 } },
    ["1445:Menethil Harbor, Wetlands"] = { map = 1437, { "MH_TH", 2 } },
    ["1446:Powderfuse Port, Riverglades"] = { map = 2548, { "RG_TA", 1 } },
    ["1453:Auberdine, Darkshore"] = { map = 1439, { "SW_AU", 2 } },
    ["1453:Ironforge"] = { map = 1455, { "TRAM_N", 1 }, { "TRAM_S", 2 } },
    ["1455:Stormwind City"] = { map = 1453, { "TRAM_N", 2 }, { "TRAM_S", 1 } },
    ["2548:Steamwheedle Port, Tanaris"] = { map = 1446, { "RG_TA", 2 } },
    ["2665:Dalaran, Alterac Mountains"] = { map = 1416, { "ZI_DA", 2 } },
    ["2665:Skywatcher Plateau, Mulgore"] = { map = 1412, { "ZI_MU", 2 } },
  },
}

T.DOCKS = {
  -- zeppelin towers (each for its own side; only the Booty Bay crossing is shared) - the routes of every tower are in its row
  { 1434, 31.4, 29.9, "H", "Orgrimmar", "Undercity" },
  { 1420, 61.8, 59.2, "H", "Grom'gol, Stranglethorn Vale", "Orgrimmar" },
  { 1411, 50.8, 13.5, "H", "Grom'gol, Stranglethorn Vale", "Undercity" },
  -- ship docks
  { 1437, 5.0, 63.4, "A", "Theramore Isle, Dustwallow Marsh" },
  { 1437, 4.5, 56.6, "A", "Southshore, Hillsbrad Foothills", "Auberdine, Darkshore" },
  { 1424, 50.7, 70.5, "A", "Auberdine, Darkshore", "Menethil Harbor, Wetlands" },
  { 1439, 32.3, 44.1, "A", "Menethil Harbor, Wetlands", "Southshore, Hillsbrad Foothills" },
  { 1439, 33.2, 40.1, "A", "Rut'theran Village, Teldrassil" },
  { 1439, 30.5, 40.9, "A", "Stormwind Harbor, Stormwind City" },
  { 1453, 21.8, 56.8, "A", "Auberdine, Darkshore" },
  { 1438, 54.9, 96.8, "A", "Auberdine, Darkshore" },
  { 1445, 71.6, 56.4, "A", "Menethil Harbor, Wetlands" },
  { 1444, 31.0, 39.5, "A", "Forgotten Coast, Feralas" },
  { 1444, 43.1, 42.8, "A", "Feathermoon Stronghold, Feralas" },
  { 1434, 25.9, 73.1, "AH", "Ratchet, The Barrens" },
  { 1413, 63.7, 38.6, "AH", "Booty Bay, Stranglethorn Vale" },
  { 1446, 68.6, 23.0, "AH", "Powderfuse Port, Riverglades" },
  { 2548, 80.6, 54.6, "AH", "Steamwheedle Port, Tanaris" },
  -- airships
  { 2665, 65.8, 83.8, "A", "Dalaran, Alterac Mountains" },
  { 1416, 12.8, 51.2, "A", "Valanaar, Zephras Isle" },
  { 2665, 57.7, 81.0, "H", "Skywatcher Plateau, Mulgore" },
  { 1412, 34.3, 26.1, "H", "Valanaar, Zephras Isle" },
  -- the Deeprun Tram: one platform in each city, both of them Alliance - a Horde character crosses on the zeppelins
  { 1453, 66.7, 33.2, "A", "Ironforge" },
  { 1455, 84.1, 50.1, "A", "Stormwind City" },
}
