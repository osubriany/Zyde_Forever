# Zyde Forever 1.5.0

Quality of life for the current Forever client: messages, bags and the bank, travel counts in miles, and combat readouts that stay readable in a fight.

## Features

- **Message window.** Whispers, party, guild, and officer, with people on the left and the chat on the right. Each line has a time. History is kept, a star pins someone to the top, and Delete removes a whisper. Guild and officer open with the last 20 lines already in chat. Officer stays hidden unless you can use officer chat. Open it with `/zyde im`, `/zyde im Name`, the Open messages keybind, or Alt-click the minimap button. A new whisper is kept and marked. The window stays closed until you open it.
- **Inventory sheet.** `/zyde inventory` opens a spreadsheet of every character's bags, bank, and worn gear, ready to copy. Equipment rows include the slot, item level, and the stat lines. When the client allows a file, it is also saved as `ZydeForever-inventory.csv`.
- **Bank in the bag window.** At a banker, the Zyde bank shows your bank bags and items. The game's bank stays open for the visit and is kept off the screen, so its item grid does not sit on top of yours. The bag bar includes a + for the next slot and shows that slot's price.
- **Quest items on the tracker.** A quest that needs a usable item from your bags gets that item on the row. Click it to use it, including during a fight.
- **Threat on nameplates.** A Threat option under Nameplates colours the bar by your threat and puts your percent on the left as a whole number. AGGRO and LOOSE sit to the right of that percent.
- **Far on party and raid frames.** Someone in another zone, or past the distance the game will measure, shows Far. The bar stays their class colour, dulled, and the portrait is desaturated.
- **Resting timer.** Lying in the Cozy Sleeping Bag shows Rest with a countdown. A line prints each minute, and a sound plays when Resting is full at 3 of 3.
- **Flight times for new paths.** The flight timer learns a path the first time you take it, including one that is not in the built-in table, and shows that time on the flight map.

## Fixes

- Swim and mounted distance on the info bar are miles, the same unit as the step total. The counts are still stored in yards.
- Chat tabs take clicks. The input box sits behind the tab row while you are not typing.
- The loot window closes once the corpse is empty, including after fast loot. A bind confirmation still leaves the window up.
- A roll toast goes away once that item has been handed out, instead of waiting out the timer.
- Loose-mob rows take a click whether the mob is loose or not. Each row keeps a solid plate so the click lands.
- The tank threat list stays up and updates during a fight. Rows stay ordinary frames, and a mob that is not fighting yet is dimmed.
- Bag and bank counts skip a read while item ids are hidden. The last good count stays, and the bags are read again after the fight and after loot.
- The farm tracker redraws after loot and after a fight. Ctrl-click in your bags still previews the item. With the pick list open, a normal click adds the item.
- A zone change in the air no longer throws away the flight you are on.
