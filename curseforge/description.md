# Gold Farm Tool

**How much gold are you really making?** Gold Farm Tool tracks your gold per hour while you farm in the open world and while you run dungeons. It counts your kills, your loot and what it is worth, the consumables you use, and the time you spend. It needs no other addon.

Made for **WoW Forever**. Available in **English** and **French**.

![Gold Farm Tool during a dungeon run](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/dungeon.png)

*A Lower Blackrock Spire session: gold per hour, run timer, boss portraits and the resets bar.*

> 💡 **First time?** A short guided tour points at every button the first time you log in. Replay it any time from the options.

---

## ✨ Features at a glance

| | Farming | Dungeons |
|---|---|---|
| ⏱️ Timer | Starts at your first kill or loot | Times every run, average and best clear |
| 💰 Gold | Gold per hour, total, loot value | Same, for the whole session and each run |
| 📦 Loot | Every item with its auction and vendor price | Boss loot tables with prices |
| 🧪 Consumables | What you used and what it cost | Same, for the whole session and each run |
| 📜 History | Sessions grouped by zone, best first | Sessions with all their runs |
| ⭐ Extras | Gathering stats, elemental pool timers | Boss portraits, rare boss finder, resets bar |

---

## 🌾 Farming

- **Gold per hour and total**: the gold you loot, plus what your items are worth, minus the consumables you use.
- **Auction house and vendor value**: auction prices are recorded by themselves when you open the auction house. If Auctionator is installed, its prices are used first.
- **Looted items** with their auction and vendor prices.
- **Monsters tab**: kills, gold earned and average value per kill.
- **Gathering tab**: fishing, herbalism, mining, skinning, chests and opened containers. Each activity shows its actions per hour, value per action and drop rates.
- **Consumes tab**: every elixir, potion, scroll, oil or food you use is detected by itself, and its auction price is taken off your gold per hour. Elixirs drunk up to 10 minutes before you start count too. Something missing or wrong? Fix it by hand in one click.
- **Elemental pools**: fishing a pool puts a timer on your minimap and world map, so you know when to come back.
- **History**: every saved session, grouped by zone and sorted by gold per hour, with your record.
- **Alerts** when your bags are almost full, or when your run reaches the length you set.

![Farming history](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/farm-history.png)

*Farming history by zone. Hover a session to see its total, kills and best item.*

> 💡 **Tip:** open the auction house once after installing. Gold Farm Tool reads the prices there and remembers them.

---

## 🏰 Dungeons

- **A separate tab** with its own timer, gold and history. It switches on by itself when you enter a dungeon, and your farm is paused.
- **Runs**: each run is timed. Your average run time and best clear time are kept.
- **Consumes tab**: what each run cost you in consumables, saved in the history with the run.
- **Boss portraits** for 35 dungeons and wings, including the new WoW Forever dungeons. Dead bosses turn grey.
  - **Left-click** a portrait to target the boss when it is close enough.
  - **Right-click** a portrait to see its loot and prices.
  - **Middle-click** marks a boss dead or alive by hand.
- **Rare bosses** glow on their portrait when they are spotted. Click the Boss tab again to target every rare nearby and mark it with a skull.
- **Resets bar**: the game allows 5 instance resets per hour. The bar shows how many you have left and when the next one comes back. One click resets the dungeon without stopping your timer.

![Boss portrait tooltip](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/boss-tooltip.png)

*Every portrait tells you what each click does.*

![Boss loot](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/boss-loot.png)

*Right-click a portrait: the boss loot table with its prices.*
- **All dungeons**: the arrow next to the gear opens a list of every dungeon, with its picture and boss levels. Unfold a dungeon to see its bosses, and a boss to see its loot.

![All dungeons list](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/dungeon-list.png)

*The dungeon list, unfolded down to the loot of Edwin VanCleef.*

![Loot tab](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/loot.png)

*The Loot tab: every item of the session with its auction and vendor value.*

![Dungeon history](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/dungeon-history.png)

*The History tab: each run of the session, and a summary of every dungeon you farmed.*

> 💡 **Tip:** hover over almost anything in the window. Tooltips explain each number: total, kills, record, time left before a reset...

---

## 🎨 Look and feel

- **Three themes**: Modern, Classic (stone, metal and the game's font) and Holo.
- Resize the window from any edge, make its background transparent, or change its scale. It switches to a one-line view when very small.
- Right-click the window or click the gear to open the options.

![Options](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/options.png)

*Options: background, portrait size, scale, language and theme.*

![Classic theme](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/theme-classic.png)

*The Classic theme.*

![Holo theme](https://raw.githubusercontent.com/YohanDerai/GoldFarmTool/main/docs/screenshots/theme-holo.png)

*The Holo theme.*

---

## ⌨️ Commands

| Command | What it does |
|---|---|
| `/gft` or `/goldfarm` | Show or hide the window |
| `/gft start`, `/gft pause`, `/gft reset` | Control the timer (reset saves the session) |
| `/gft stats` | Summary in the chat |
| `/gft history` | Your last 10 sessions and your record |
| `/gft options` | Open the options |
| `/gft tutorial` | Replay the guided tour |
| `/gft help` | List every command |

---

## ❓ FAQ

**Does it need other addons?** No. Auctionator is used if you have it, but it is optional.

**Does it work in groups?** Yes. Loot rolled by anyone in your group still counts toward rare boss detection.

**Where are my sessions saved?** In your WoW saved variables, per character.

---

## 🙏 Credits

- Boss and loot data come from **AtlasLoot Continued** (Okrah, Lag, Daviesh and contributors), under the GPL v2 license.
- Fonts: **Inter**, under the SIL Open Font License.
- Gold Farm Tool is released under the GPL v2 license. The source code is included in the download.

Found a bug or have an idea? Leave a comment, I read them all.
