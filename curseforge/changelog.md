# 2.1.0

- New tab: Crafting, for enchanters and crafters who work for tips in a city. Click Start: the gold other players give you in trades and the gold you take from the mailbox is counted, with the customer's name, your average per commission and your gold per hour.
- The materials a customer provides are noted, never counted as profit. Auction sales are shown apart, without the returned deposit. Your own bids returned by the auction house and gold sent by your other characters are not counted.
- A payment that should not be there? The red cross removes it, and puts it back.
- Crafting has its own history. It pauses by itself when you enter a dungeon or go back to farming.
- Walk out of the dungeon and let another character of your group reset it: your reset counter now follows right away, without logging out. Both characters need GFT 2.1.0.
- Only someone who was in your group during that run can count as having reset your dungeon.

# 2.0.4

- Resets made by another character of your group while you were logged out are now counted. When you log back in, GFT notices that the dungeon is a new copy (you are back at the entrance, or a boss you already killed dies again), ends the run and takes one reset.
- If that other character also runs GFT, both addons tell each other about the reset, so it shows as soon as you log in, with the exact time.
- The group leader who resets a dungeon without having entered it (second account) now sees that reset counted too.

# 2.0.3

- Dynamic Region: the scenery and colors now fade softly from one region to the next, over 3 seconds, instead of switching at once.

# 2.0.2

- Fixed: in a narrow window, the detail next to "Net" could overlap the title. It now gets shorter when space is missing.

# 2.0.1

- Two themes have clearer names. Aurora is now Dynamic Time: the sky follows the time of the game. Ambience is now Dynamic Region: the scenery follows where you are. Your chosen theme is kept.
- Modern has a new background: soft slate with a touch of violet and blue, instead of plain black. It is still the simplest theme, and it can still be made transparent.
- Commands: `/gft theme time` and `/gft theme region`. The old names still work.

# 2.0.0

- New look: rounded cards, clearer text, and one font everywhere (Outfit).
- New theme, Aurora: the sky of the window follows the time of the game, from dawn to night, with soft transitions.
- New theme, Ambience: the scenery follows the zone or dungeon you are in. Similar places share the same look.
- Obsidian replaces the Holo theme. All the other themes have been redrawn. Modern stays plain.
- The theme is now chosen from a menu in the options. There are ten.
- New: a gold per hour curve, next to the number, in every theme.
- Lighter: all moving backgrounds are gone.
- Item names, messages and buttons are easier to read.
- New files in the addon: restart the game after updating, /reload may not be enough.

# 1.9.1

- New: hovering an item in a Gold Farm Tool list opens two cards. Left: the item with the game's own lines only, nothing added by other addons and no comparison with your gear. Right: what it can disenchant into, with the average value in large text, the chances and whether disenchanting or selling is worth more.
- Boosts are no longer mistaken for shared farming. A group member who only pays you in gold is counted as a tip, with nothing to share. A member who hands you loot still gets an equal share.
- If the addon guesses wrong, one click switches a player between tip and share.

# 1.9.0

- New: trades with group members are counted. What you receive is added to your loot, what you give is taken off.
- New: loot sharing. After a trade, the top of the loot list shows the total to share, each share, what you already gave and what is left to give. Equal shares, and everyone pays for their own consumables.
- Trades count for up to 1 hour after you leave or pause, even if the group has disbanded. Do them before pressing Reset. The red cross stops counting a trade.
- Raid resets now use the resets bar, like dungeons: 5 per hour. Before, the bar ignored raids and dropped to 0 only when the game refused the entrance.
- New file in the addon: restart the game after updating, /reload is not enough.

# 1.8.0

- New: disenchant value. Hover a green, blue or epic weapon or armor in the loot list, in the details of a run or in a boss loot table to see what it can disenchant into, with quantities, chances, auction prices and the average value.
- A green line tells you when disenchanting is worth more than selling the item.
- The game doesn't give these chances to addons: they are the known WoW Classic rates, by item level. Tell us if you see something different.
- New file in the addon: restart the game after updating, /reload is not enough.

# 1.7.3

- Works alongside other addons that scan the auction house. The game allows one full scan every 15 minutes, shared by all addons: GFT now reads a scan started by another addon and saves its prices too.
- A scan refused by the game no longer counts as done. GFT tells you, and can try again after 5 minutes.

# 1.7.2

- New option (gear icon): choose where auction prices come from, Auctionator or GFT. Auctionator is used by itself if you have it.
- Fixed: with Auctionator installed and its automatic scan off (its default setting), nobody was scanning the auction house and prices got old. GFT now scans in its place when you open the auction house.
- The scan buttons are clearer: "Scan the AH: Now / Auto".

# 1.7.1

- Earned - consumables = net: now shown in the total box, at the top of the Consumes tab, in the details of each run and session, and in chat when a run ends.
- Gold per hour no longer starts deep in the red after drinking an elixir. The price is spread over how long the effect lasts (10 minutes for a potion). The net still takes the full price off right away.
- The list of runs in the Dungeon history now shows what each run earned, net. Hover a run for its bosses and details.

# 1.7.0

- Consumables now count: elixirs, potions, scrolls, oils, food... Every one you use is detected by itself (action bar, macro or bags) and its auction price is taken off your total and your gold per hour.
- New Consumes tab, in Farming and in Dungeon: what you used and what it cost. Something missing or wrong? Add it by hand, or remove it with the red cross.
- Elixirs drunk up to 10 minutes before you start or enter the dungeon count for that run.
- The cost is saved for each run and each session in the history.
- English and French checked everywhere: dungeon names in reset messages, percentages and a few leftovers fixed.
- New file in the addon: restart the game after updating, /reload may not be enough.

# 1.6.3

- Fixed Reset leaving the dungeon's green slot unchanged when the game gives no answer, for example after your group has split up. After 3 seconds without an answer, the slot now counts as used and comes back 1 hour later.
- When the game refuses the reset because someone is still inside, the slot stays green and the chat tells you why.

# 1.6.2

- Much lighter on your game: the window, the loot feed and kill detection now only redraw what actually changed (about 95 % fewer calls to the game every second, nothing redrawn every frame by the loot feed).
- No change to what you see or how it counts.

# 1.6.1

- Fixed weapons and armor counted far too high (a green worth 2g shown at 50g) when only overpriced listings were left on the auction house. They now count at their usual low price over the last days.
- Hover such an item in Gold Farm Tool: a line tells you when current listings are overpriced.

# 1.6.0

- Dungeon timer option: start it at the first fight, as soon as you enter, or by hand with Start (Manual). Click the option to switch.
- The Dungeon timer now stops when you leave the dungeon, and starts again when you come back. Time spent outside between runs no longer counts in your gold per hour.
- Resets bar: the current dungeon shows as a green slot, the one it will take when you reset it. Hover the bar to see its name.

# 1.5.0

- Rare alerts: as soon as a rare's health bar shows up, a sound plays and its name appears in the middle of the screen and in chat. In dungeons and while farming, no need to target it.
- Pick the sound in the options: 14 alert sounds (raid warning, ready check, alarm clock, boss whisper, war horn, epic loot...) or none. Click to hear the next one, right-click for the previous one.
- A skull appears above the rare, without targeting it. Only you see it (the game's real mark needs a click). On/Off in the options.
- The same rare alerts once every 5 minutes, even if it leaves your view and comes back.

# 1.4.1

- Resets: the game allows 5 resets per hour for all dungeons together, not 5 per dungeon. One resets bar for every dungeon again, and the "other dungeons" line is gone.
- Only resets take a slot, given back 1 hour later. Entering a fresh dungeon costs nothing, and neither does a dungeon the game resets by itself after 30 minutes outside.
- Hover the resets bar to see which dungeon took each slot and when it comes back.
- A dungeon you never left (logged out inside) no longer blocks a slot forever.

# 1.4.0

- Net auction prices: every auction value now has the 5% auction house cut taken off. "AH value" becomes "Net AH". In Auto mode, an item goes to the vendor when the vendor pays more than the net auction price.
- Selling advice: hover an item in Gold Farm Tool, or open its price trend, to get one line of advice. Good time to sell, better wait, sell it to a vendor, or usual price. It compares today's price with its usual price over the last days.
- Resets of other dungeons: after leaving a dungeon for another, a small line above the resets bar shows the dungeon you left, with its resets left and when the next one comes back. Hover it for every dungeon.
- "A reset is available again" now warns for every dungeon, not only the one you are in.
- "You have entered too many instances recently" no longer empties the resets of the dungeon you just left when another dungeon is full: the refusal is for the full one.

# 1.3.0

- History: click a session to see everything you looted, with auction and vendor totals. In dungeons, the loot is split run by run. Runs of the current session are clickable too.
- Price trend: click any item (session detail, Loot tab, boss loot) to open a 7-day auction price chart: daily low and high, peak, lowest price, vendor price and the change over the last 3 days.
- Daily auction prices come from Auctionator's history when it is installed, and Gold Farm Tool now keeps its own daily record (8 days).
- Shift-click on an item still links it in chat.
- Sessions saved before 1.3.0 only kept their total, so they have no loot detail.

# 1.2.1

- Loot feed: each row now shows the quantity looted, the auction total and the vendor total. The price used in your gold total is in gold.
- With the loot feed on, the game's own loot toasts are hidden, so only the Gold Farm Tool feed shows. Option "Hide the game's loot", or /gft feed game.

# 1.2.0

- Price rules by quality: white materials, white equipment, green, blue and epic items can each use auction, vendor or the default source.
- Click the AH or Vendor header above the loot list to use only that column (click again: Auto).
- On-screen loot feed: every item and coin you loot shows up with its icon and value, then fades away.
- Combat and gathering timers, to the millisecond (off by default).
- Minimap button (it stays on screen if another addon hides the minimap) and a Gold Farm Tool page in Options > AddOns.
- New "Prices and displays" options panel. "Move the displays" lets you drag the feed and timers anywhere.
- New commands: /gft feed, /gft move, /gft timer combat | gather, /gft minimap.

# 1.1.2

- Auction prices: "Scan" button in the options, plus auto scan on/off. No other addon needed.
- With Auctionator: the most recent price wins, prices update right after its scans, and prices older than 2 days are shown in grey.
- Blackrock Spire: the shared entrance hall no longer picks the Upper wing, Hordemar City now means Lower.
- New /gft state command: timer, dungeon and wing at a glance.

# 1.1.1

- Disenchanting: a disenchanted item looted during the session no longer counts, its shards replace it. New "Disenchanting" section in the sources list.
- Dungeon timer: starts as soon as you or a group member is in combat, or at the first loot, even after Cancel or a pause. A dungeon entry the game did not report is caught too.

# 1.1.0

- Gold goal: set a target in gold, see a progress bar and the estimated time left, in farming and in dungeons.
- Grey items sold automatically at vendors, unless another addon already does it (hold Shift to skip).
- Works with fast-loot, auto-open and fast-chest addons.
- Three new themes: Faction (Horde or Alliance, with its emblem), Goblin (gold, coins and a treasure chest) and Scourge (rune circle, blood drops and skulls), plus Class color and Murloc.
- Animated mascots: click the murloc, the goblin or the ghoul.

# 1.0.0

First public release.

- Gold per hour, total and loot value for farming and dungeons, with separate timers and histories.
- Auction prices recorded when you open the auction house. Auctionator is used first if installed.
- Gathering tab, and elemental pool timers on the minimap and world map.
- Dungeon tab: run timer, boss portraits for 35 dungeons and wings, loot and prices, rare boss detection and search, resets bar.
- List of all dungeons with their bosses and loot.
- Three themes, English and French, and a guided tour.
