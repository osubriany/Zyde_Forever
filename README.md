# Zyde Forever

A quality-of-life addon for **World of Warcraft: Forever**: the classic world on the modern game client (Interface 16001). It cleans up the interface, adds reminders for warriors, hunters and warlocks, makes questing and gearing smoother, and includes **GearAdvisor**, a gear upgrade scorer for your class and spec, and the **Level planner**, which plans the fastest levelling route from your quests.

Every feature can be turned on or off on its own. Type `/zyde` in game to open the options window.

## Installing

1. Download this repository (Code → Download ZIP) and unzip it.
2. Rename the folder to `Zyde_Forever` if it isn't already, and put it in
   `World of Warcraft\_forever_\Interface\AddOns\`.
3. Restart the game (not just `/reload`: the game only picks up new files on a full restart).
4. Type `/zyde` to choose which features you want.

### Works with (optional)

| Addon | What it adds |
|---|---|
| [Questie](https://www.curseforge.com/wow/addons/questie) | Needed for Questie drop chances and quest mobs nearby; also improves the quest tracker and quest object alert |
| AHledger | Needed for vendor / auction advice; adds auction prices to the scrap list |
## Features

### Interface
- **Unit frames**: flat, clean player, target, pet, party and raid frames.
  - Buffs and debuffs like the game's own frames: the target's debuffs (yours first) and buffs, your debuffs and buffs, with time left. (Can be turned off in `/zyde`.)
  - Party frames show each member's mana, rage or energy.
  - Raid markers (skull, cross...) on the frames and on Zyde's nameplates; leader, master looter and tank / healer icons in a group; a gold edge on the target frame for elites and bosses, silver for rares.
  - Optional target of target frame (on in the `/zyde` window).
  - Shift-drag any frame to move it (out of combat).
  - The target's cast bar.
  - Hunters get a pet frame with a happiness face, the pet's buffs and an XP bar.
- **Nameplates**: flat enemy nameplates in the unit frames' style.
  - Your target's plate stands out: a white edge, a little bigger, the other plates slightly faded. It also shows its health % (one decimal) inside the bar.
  - Full name above the bar; level badge with + for elites, a silver dragon for rares, a skull for bosses.
  - Cast bar (orange = you can interrupt, gray = you can't) and your own debuffs with time left.
  - Aggro: a pulsing glow and "AGGRO" on mobs attacking you (orange "AGGRO?" when about to), in a group or solo with a pet out. When you tank (tank role, or a warrior in Defensive Stance) in a group: "LOOSE" on mobs fighting your group that aren't on you.
  - Bosses (dungeon and raid) have a purple bar.
  - Warriors: the bar turns orange below 20% health (Execute range).
  - With Questie: the quest icon, your count (3/8) and the drop chance sit together on the right.
  - Friendly and object nameplates keep the game's look. In dungeons and boss fights the game may hide some details (health, threat, debuff times).
- **XP readout**: a small, draggable XP % in place of the XP bar, showing rested XP and time to level. Hunters also see their arrow or bullet count here, and warlocks their Soul Shards.
- **Info bar**: three short lines you can drag (on by default). Collapsed it shows where you are, gold, bag space, and ammo (arrows, bullets, or throwing-weapon durability). **Max** opens a third line: steps walked (about 2 yards each), yards swum, yards ridden, and times you press jump. **Min** hides that line. The travel counts are kept for this character, including across a reload. Flight-path taxis are not counted as riding.
- **Reminder icons**: icons to the right of your character. Shift-drag any icon to move the column.
  - **Warrior:** Battle Shout missing or running out, Overpower / Execute / Revenge / Victory Rush ready, Thunder Clap missing on your target, wrong stance, Sunder stacks while tanking, target **too far** for melee in a fight.
  - **Hunter:**
    - no Aspect, or Cheetah / Pack on in combat
    - Hunter's Mark missing (solo only)
    - target **too far or too close** to shoot
    - Mongoose Bite ready, Mend Pet needed
  - **Shaman:**
    - weapon imbue missing or under a minute left
    - Lightning Shield missing or on its last charge (in combat, or with an enemy targeted)
    - Earth Shock ready while your target casts something you can interrupt
    - a totem out of range (you no longer have its buff)
    - no Ankh when you can Reincarnate
  - **Warlock:**
    - demon armor, demon or Healthstone missing, low or empty Soul Shards, Life Tap between fights
    - a Soulstone in a group, a Firestone or Spellstone on your weapon
    - target **too far**, Nightfall and Decimation ready, Spell Lock to interrupt, Health Funnel needed
  - **Everyone:** Well-Rested running low, gear needing repair, low on food or water.
- **Hide Blizzard bar art**: removes the action bar art and the bag bar.
- **Hide micro menu**: removes the row of small game menu buttons (character, spellbook, talents, quest log, social, game menu). Their keybinds still work.
- **Tidy action bars**:
  - Short keybind labels: `a-1` becomes `A1`, Mouse Button 4 becomes `M4`.
  - Empty slots are hidden, and show again while you drag a spell or item.
- **Character screen gear**:
  - Rarity borders and item levels on your gear.
  - A green arrow on a slot when your bags hold an upgrade for it.
  - **Bag upgrades** checks regular bags by capacity. The target starts at 8 slots at level 10 and rises by 2 every 10 levels, up to 16. Orange means 1–2 slots short, red means 3 or more. A green arrow points out a larger usable bag in your inventory. Specialty bags are exempt.
  - Empty slots stay a quiet gray unless your bags can fill them.
  - Your average item level in the window's header.

### Hunter
- **Ammo**:
  - Arrows / bullets left and how long they'll last.
  - A warning when you leave town low.
  - A **Fill quiver** button at ammo vendors. It only fills your quiver or ammo pouch, never your normal bags, and grays out once it's full.
  - A waypoint to the nearest ammo vendor (click the Arrows line, or `/zyde ammovendor`).
- **Pet care**:
  - Keys to feed your pet the right food from your bags, and to call or revive it.
  - Reminders when it's hungry or missing.
  - A Growl autocast reminder: off in a group, on when solo.

### Warlock
Open `/zyde` and choose **My Class** to configure your Warlock.
- **Soul shards** shows your count in the XP readout. **Warn below** defaults to 3. Below that count, the reminder bar shows low shards between fights outside resting areas. Leaving town or an inn also triggers a message and sound. Set it to 0 to keep only the empty-shard reminder.
- **Shard goal** sets when Ability highlight stops suggesting Drain Soul (default 3, 0 disables the suggestion). Hover the shard count for your goal, excess shards and dedicated soul bag usage.
- **Grimoire labels** remembers each summoned demon's spellbook per character. The Demon training checklist shows **Summon** until Zyde reads that demon's spellbook, then **Scanned**. English trainer books show **Known** for learned ranks, **Bag** for unlearned books you carry, **Buy** for the highest unlearned rank you can use and afford per ability, **Skip** when you carry a higher rank or can buy one (hover for the page), **New** for other unlearned ranks and **?** when the demon or rank needs checking. New ranks may still require a higher level.
- **Soulstone guidance** suggests a living, connected Priest, Paladin or Shaman when making and using a Soulstone, preferring the healer. An orange reminder names the recipient during the final five minutes when the timer is available. Check assignments first. Hover the shard count to see a detected Soulstone and remaining time when available.
- **Demon care**:
  - A key to summon your last demon (or your Imp with no shard), with Fel Domination first in a fight.
  - A key to use your best Healthstone, or make one.
  - A Torment autocast reminder: off in a group, on when solo.

### Groups
- **Group finder helper**: puts groups with room for your role first, with one-click whisper to the leader.
- **Guild member list**: class-colored names, each member's level colored by how close it is to yours, and their zone on hover.
- **Markers**: hold a key for a wheel of target markers (skull, cross, moon...), then click the one you want. Letting go closes that wheel. World markers are a small grid of squares: press the key to show it, press again to hide it, and drag the title to move it. Click a square, then the ground. The last square clears every world marker. The grid stays open so that ground click is not swallowed by the box.

### Questing & leveling
- **Quest tracker**: replaces the game's tracker.
  - Quests ready to turn in come first, then this zone's quests nearest first. Other zones are folded away and finished objectives hidden.
  - Click a quest to open the map; right-click opens the quest log. Both work during a fight.
  - Questie's own quest tracker is turned off while this one is on, and comes back if you turn this off.
  - A long list scrolls with the mouse wheel once it reaches the bottom of the screen (`/zyde questheight <pixels>` caps it lower).
  - Text size slider in the `/zyde` window.
- **Quest object alert**: a glow, a bobbing **!** and a ping on nearby objects you need to pick up for a quest. Loot from mobs you kill for a quest isn't marked. In dungeons the game hides object names, so (with Questie) objects there get a dimmer glow when one of your quests needs objects in that dungeon: a guess, without the ping.
- **Icons over nearby objects**: the game's interact icons over herbs, ore and chests, spotted from further away.
- **Quest mobs nearby** (Questie): a gold edge on quest mobs' nameplates, a count of them near you, and a key to target one.
- **Rare announcer**: when a rare or rare elite shows up (nameplate, target, mouseover or minimap marker), its name flashes on screen with a sound and a chat line, once per 5 minutes. The quest mob target key goes for rares you've just seen first.
- **Reputation tracker**: a window of the factions you pick. Each line shows the standing and a bar of progress through it, including the hidden points after Exalted. Pick opens the factions you know. The list is kept for this character.
- **Magical Awareness**: at level 60, a button offers the Elemental Attractor or Arcane Censer whenever the 2 hour Magical Awareness buff is missing. One click uses it.
- **Alterac Valley quests**: talking to the quest giver accepts and turns in the repeatable Alterac Valley quests (armor scraps, supplies, crystals, blood, Call of Air, and stables). Hold Shift to do that visit yourself.
- **Questie drop chances** (Questie): the drop % and your odds of getting the item on your next kill, under Questie's nameplate icon.

### Bags & vendors
- **Recent** shows your loot from the last five minutes above General, newest first. Looting more of an item brings its stacks back to the front. Upgrades, Perma and Keys keep their places. The section clears on reload and stays out of the bank and Bag order view.
- **Scrap list**: when your bags are full, the three cheapest items to throw away. Right-click one to keep it.
- **Vendor / auction advice** (AHledger): "Vendor it", "Auction it" or "Keep" in item tooltips, at merchants and at the auction house. Hold Shift for the details. At the auction house its "Post on the AH" list takes the spot of AHledger's posting panel, which stays hidden while it's up.

### Travel & gathering
- **Map markers**: your own named markers on the world map, kept between sessions (every character sees them). Alt-click the map to drop one and name it, alt-click a marker to remove it, right-click to rename it.
- **Flight master shortcut**: flight masters open the flight map directly. Hold Shift to talk to them instead.
- **Keep tracking after death**: turns Find Minerals, Find Herbs and similar tracking back on after you die.
- **One Button Fishing**: the same key casts and reels in.

### GearAdvisor (`/ga`)
Scores gear for your class and spec.
- **Planner window** (`/ga` or the minimap button):
  - **My Gear:** what you wear, each slot's value and its best known upgrade.
  - **Dungeons:** which dungeon at your level to run next, and its chance of dropping an upgrade per run. Upgrades are listed under each boss with their drop chance; items you can't wear yet show the level they need.
  - **By Slot:** the best upgrades known for each slot, from your bags and from dungeons.
  - Boss loot is built in, including Forever's new dungeons; no loot addon needed. Drop chances come from the cMaNGOS classic database (GPL-3.0); Forever's new bosses and items come from [DungeonMaster](https://www.curseforge.com/wow/addons/dungeonmaster) by MalkDev (GPL-3.0). Forever's new items have no known drop chance yet.
- A short verdict in item tooltips: upgrade %, or "can't wear until level N".
- Upgrade marks on quest rewards and on items in your bags. While quest marks are on, Zygor's own quest reward arrow is turned off, and comes back if you turn them off (`/ga quest`).
- Advice on loot rolls.
- A popup when you loot an upgrade. The popup stays away while the Naked equipment set is worn.
- At the auction house: an upgrade arrow on listings, the upgrade % while Alt is held, and an Upgrades panel that opens when a search finds upgrades.

### Level planner (`/lp`, needs Questie)
Plans the next hour of levelling for the most XP per minute, and keeps re-planning as you go.
- **Step list:** each step with an icon, the reason it's there, its XP and time, a live progress bar for the current objective, zone headers, and when you'll reach the next level.
- **Arrow and map pins** to the next step (TomTom's arrow if you have TomTom). After you die, they point to your corpse.
- **Quests:** every quest Questie knows, with pre-quests and follow-ups in chains. Solo it stays on yellow and easier quests; orange, red and elite quests wait until you're grouped (`/lp group on` or in a party). Quick grey quests near you still count.
- **Travel:** walking, zone crossings, flight paths (learned at each flight master), boats, zeppelins, the Deeprun Tram and your hearthstone.
- **Extra stops when they pay off:** learning new flight paths, your class trainer, selling junk and repairing, setting your hearthstone at the next hub, and grinding when quests run out.
- **Dungeons:** a run counts as one big step with its quests picked up first. It's planned when it beats questing, or when you're grouped.
- **Helpers:** planned quests are picked up and turned in for you (hold Shift to do it yourself); a key targets the next step's NPC and puts the star marker on it; a button for the current quest's usable item; quest log clean-up advice when your log is nearly full.
- **Learns your pace:** your kill speed, objective times, dungeon runs and flight times make the estimates better as you play.
- Every number is in `LevelPlannerConfig.lua` if you want to tune it.

## Keybindings

Set these under **Game Menu → Options → Keybindings → AddOns → Zyde Forever**:

| Binding | What it does |
|---|---|
| One Button Fishing | Casts, and reels in when a fish bites |
| Target nearest quest mob or rare | Targets a rare you've just seen, else a nearby mob you need for a quest |
| Feed pet (best food in bags) | Feeds your pet food it likes |
| Call or revive pet | Calls your pet, or revives it if it's dead |
| Marker wheel (hold) | Hold for the target marker wheel. Letting go closes it |
| World markers | Show or hide the world marker squares. Drag the title to move them |

Under **LevelPlanner**:

| Binding | What it does |
|---|---|
| Use quest item | Uses the usable item of your current planned quest |
| Target next step's NPC (and star it) | Targets the NPC of your next step and puts the star marker on it |

## Commands

`/zyde` on its own opens the options window. `/zyde help` lists everything.

| Command | What it does |
|---|---|
| `/zyde unlock` / `lock` | Unlock the unit frames to drag them, empty ones included (Shift-drag works without unlocking), then lock them again (they also lock when combat starts) |
| `/zyde resetframes` | Put the unit frames back in their default spots |
| `/zyde resetxp` | Move the XP readout back to the top of the screen |
| `/zyde resetquests` | Move the quest tracker back to its default spot |
| `/zyde resetmobs` | Move the quest mob count back to its default spot |
| `/zyde resetreminders` | Move the reminder icons back beside your character |
| `/zyde questheight <pixels>` | The tallest the quest tracker gets before it scrolls (0 = down to the bottom of the screen) |
| `/zyde questalert` | Turn the quest object alert on or off |
| `/zyde questicons` | Turn the icons over nearby objects on or off |
| `/zyde questrange <yards>` | How far away quest objects are spotted (default 30) |
| `/zyde scrap` | Turn the scrap list on or off |
| `/zyde scraptest` | Preview the scrap list now |
| `/zyde scrapreset` | Let items you marked to keep be suggested again |
| `/zyde vendor` | Turn the vendor / auction advice on or off |
| `/zyde ammovendor` | Hunters: waypoint to the nearest ammo vendor |
| `/zyde ammowarn <number>` | Hunters: warn when leaving town with less ammo than this (default 600, 0 = off) |
| `/zyde test` | Preview the reminder icons |
| `/zyde errors` | Show the last Lua errors from any addon, even with error pop-ups turned off |

Troubleshooting:

| Command | What it shows |
|---|---|
| `/zyde petdebug` | Your pet's mood, buffs and food, as the game reports them |
| `/zyde shardwarn <number>` | Warlocks: low shard threshold outside resting areas (default 3, 0 = empty reminder only) |
| `/zyde rangedebug` | Your target's range readings (hunters: Auto Shot, Wing Clip; warriors: Rend, Hamstring, Sunder; ~10 yd) |
| `/zyde mapnotes` | How many map markers you have; `/zyde mapnotes clear` removes all markers from the map that is open |
| `/zyde auradebug` | Your target's debuffs as the game reports them (name, spell ID, stacks) |
| `/zyde mobsdebug` | Nearby nameplates, and why each is or isn't counted as a quest mob |
| `/zyde questdebug` | Why the quest object you're facing is or isn't detected |

GearAdvisor:

| Command | What it does |
|---|---|
| `/ga` or `/ga plan` | Open the planner window (also the minimap button) |
| `/ga help` | List GearAdvisor's commands |
| `/ga minimap` | Show or hide the minimap button |
| `/ga summary` | Your gear summary |
| `/ga score <item>` | Score an item: Shift-click one in, or hover it |
| `/ga bags` | Upgrades in your bags |
| `/ga spec <spec>` | Set the spec gear is scored for (for example `arms`, `bm`, or `auto` to detect it) |
| `/ga tooltip` | Turn tooltip lines on or off |
| `/ga quest` | Turn quest reward marks on or off |
| `/ga arrows` | Turn bag upgrade arrows on or off |
| `/ga rolls` | Turn loot roll advice on or off |
| `/ga toast` | Turn the upgrade popup on or off |
| `/ga ah` | An auction house upgrades report |

Level planner:

| Command | What it does |
|---|---|
| `/lp` | Show or hide the step list |
| `/lp help` | List the level planner's commands |
| `/lp next` | Skip the current step's quest (`/lp reset` brings skipped quests back) |
| `/lp replan` | Plan again from scratch |
| `/lp why <quest>` | Why a quest is or isn't in the plan (or Alt-click it in your quest log) |
| `/lp group on` / `off` | Plan elite and orange or red quests for a group |
| `/lp auto on` / `off` | Picking up and turning in planned quests for you |
| `/lp cleanup` | Quests in your log the plan doesn't use |
| `/lp learned` / `forget` | What it has learned about your pace, or clear it |
| `/lp arrow` | Show or hide the arrow |
| `/lp debug` | Planning details in chat |

## Notes

- Built for the WoW Forever client. Some game information is hidden from addons in combat ("secret" values), so a few features pause or fall back to the last known value during fights.
- Settings are saved per account in `ZydeForeverDB` (and `GearAdvisorDB`, `LevelPlannerDB`); the level planner also keeps per-character data in `LevelPlannerCharDB` (your flight paths, hearthstone and pace).
- Found a problem? `/zyde errors` shows recent errors to include in a bug report.

## Licence

Zyde Forever is free software, released under the [GNU General Public License v3.0 or later](LICENSE). You may use, change and share it, as long as anything you share that's built from it is under the same licence.

GearAdvisor's boss loot data comes from cMaNGOS classic-db, DungeonMaster and SimGear Forever; see [CREDITS.md](CREDITS.md) for links, licences and notices.

World of Warcraft and its content are © Blizzard Entertainment.
