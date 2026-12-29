-- Beasts that do not simply stand in the world: what has to be done until they appear.
-- Kept by hand, tools/import_wildlife.py does not touch this file. Sources: DATA_SOURCES.md.
local _, HP = ...

HP.Reference.beastPaths = {
    -- Ta'shkal, called at the Lonely Lantern
    [268231] = {
        map = 2482, x = 264, y = 649,
        warning = "If another hunter has just called the cat, your figurine is gone and no new cat appears. Look around the lantern first. How long the wait is, is not known.",
        steps = {
            { item = 276909, name = "Corrupted Cat Figurine",
              text = "Lies below the surface of the green fel pools in Felblood Scar, bound when picked up. Not every place is filled at the same time.",
              spots = { { 432, 750 }, { 444, 758 }, { 440, 820 }, { 440, 832 }, { 475, 745 }, { 475, 773 }, { 482, 781 }, { 483, 827 } } },
            { title = "Go to the Lonely Lantern",
              text = "It stands in Malorne's Retreat, on the slope above Mourning's Rest. It can only be clicked with the figurine in your bags.",
              spots = { { 264, 649 } } },
            { title = "Call and tame the cat",
              text = "Best at level 58, the cat is level 57 or 58. Stable your pet beforehand so that the slot is free. Clear the enemies around, set a Freezing Trap at the lantern, click the lantern and tame the cat as soon as it appears." },
        },
    },
}
