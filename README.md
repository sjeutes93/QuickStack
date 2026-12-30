# 🪙 QuickStack

**Restock in seconds.** Hold **Alt** and left-click an item at a vendor to buy the amount you set for that item. A small World of Warcraft addon with a per-item amount slider, a draggable minimap button, a WoW-style menu and a built-in bug report.

*Nachkaufen in Sekunden: Alt + Linksklick beim Händler kauft die Menge, die du pro Item einstellst.*

## 1.15.0

- Works with Retail 12.1.7 and WoW Forever.
- Restock reminder at login for "top up" items below their target (can be switched off).
- Add reagents picks the lowest quality tier on Retail without an extra command.
- Fixes for vendors that list an item twice, the reagent bag, statistics and blocked confirmations. See [CHANGELOG.md](CHANGELOG.md).

## 1.14.1

- Spot up to three potential resales when you visit a vendor, even with an empty shopping list. Click a tip to compare that vendor's offers.
- Open Trade opportunities with /qs ah to review vendors visited in the last 90 days. Set a minimum profit in gold per bundle.
- Compare the bundle cost, estimated auction value, profit after the selected fee and percentage return on cost. Check price age and the regional TSM sale rate where available.
- Buy one vendor bundle manually. QuickStack checks the offer again and respects your visit budget, price caps and confirmation threshold. Tips never trigger purchases or add items to your restock list.

Use Auctionator with recent scan data or TradeSkillMaster with DBMarket. QuickStack uses Auctionator first. These estimates exclude lost deposits and assume a sale at the quoted price. An exclamation mark flags prices older than one day or of unknown age. Select the AH fee in /qs ah (5% by default or 15%). Tips show the auction price per item and profit per bundle after deducting the fee and purchase cost. Green requires at least 10% return, recent price data, known supply below 20 units and no low sale rate warning. QuickStack flags 20 or more units at the last recorded Auctionator daily peak as high supply. This fixed threshold cannot measure demand. Missing quantity data prevents a green tip. Offers are grouped by risk, then ranked by net profit. Red flags old prices, a regional sale rate below 5% or a return below 10%. Other offers appear in amber. The regional sale rate describes past auctions across the region. Check your own auction house before buying.

Only coin offers with known, eligible binding types appear. Revisit vendors after updating to populate the list. Historical entries have no purchase button.

## 1.13.0

- Open the cart with /qs cart. Prioritize favorites, skip individual items and turn past purchases into restock targets.
- Set a gold limit per vendor visit. Automatic restocking is off by default. Enable it for individual targets to refill them when you open a vendor outside combat.
- Compare vendor prices with Auctionator or TradeSkillMaster, review recent price changes and see estimated reputation discounts where available.
- Plan stops using the lowest recorded price for each item. Check missing supplies and estimated costs from the minimap.
- Try the compact vendor panel, dark theme and updated item icons. Assign Buy All in WoW's key bindings.
- Link profiles to specializations and transfer settings and shopping lists between installations.

### Shopping safely

The visit limit applies to QuickStack purchases only. Set it to 0 for no limit. Review automatic targets before visiting a vendor after an import. Importing replaces matching profiles and can enable automatic purchases. Purchase history, price observations and statistics stay local.

Routes use observations from the last 90 days. Stock and travel costs may change the best choice. Market data depends on your installed addons. The vendor's displayed price already reflects applicable discounts.

### Managing your list

Use /qs to search your active list by name or ID. Click the sort or category button to cycle options. Filters only change the list view. Buy All includes eligible items hidden by filters and respects cart exclusions and the remaining budget. Change menu scale with the UI percentage button in Settings.

The minimap tooltip shows missing restock targets. Open a profession, select a recipe, enter a craft count and click Add reagents. If the profession window is unsupported, use the commands below.

### Commands
- Compare needed items shared by vendors. Best saving of at least 10% and 1 silver, quotes up to 90 days old. Click the tip or use /qs way for TomTom, map or coordinates.
- Open a profession. Retail /qs recipe 20 12345 uses recipe ID 12345 for 20 crafts. Append 1 to choose the first reagent in each multi-choice slot. Classic with legacy trade skill API /qs recipe 20 uses the selected recipe.
- Required materials become restock targets in the active profile. Higher targets remain. Fixed amounts switch to target mode. No automatic purchase.

The queue buys complete bundles for coins only. It stops after four seconds without matching bag and money changes. Check inventory before retrying. Price quotes older than 180 days are removed on load. Distances are straight-line estimates.

## Features
- One-click buying with a modifier key (Alt, Ctrl or Shift)
- Your own amount per item (slider, or type any number up to 1000), saved automatically
- "Top up to" mode: buy only what is missing to reach a target in your bags
- Profiles per character, export and import of your item list
- Optional confirmation before expensive purchases
- Items are added on their first Alt-click, or by dragging them from your bags into the menu
- Plans quantities using listed stock, available money and estimated bag space
- Optional maximum price per item
- "Buy all" button next to the vendor window and a chat hint when another vendor is cheaper
- Price table at the vendor and in tooltips, comparing with the cheapest vendor you have seen (e.g. reputation discounts)
- Draggable minimap button that opens the menu
- Native WoW look: dialog frame, panel buttons, slider bars
- Entry in the game's options (Esc > Options > AddOns), also via `/qs options`
- Uses LibDataBroker / LibDBIcon when available (minimap button collections, broker displays), otherwise its own minimap button
- In-game update notice via version exchange in guild, group and raid (can be switched off)
- Statistics tab: purchases (where and for how much), sales to vendors and balance
- Bug report tab that adds recent errors and a debug log; debug mode in the settings
- Settings tab
- English, German, French, Spanish and Russian, no libraries

## Usage
1. Click the coin icon on the minimap, or type `/qs`
2. In the **Items** tab, set the amount for each item
3. At a vendor, hold **Alt** and **left-click** an item

| Command | Description |
|---|---|
| `/qs` | Open or close the menu |
| `/qs cart` | Open the cart |
| `/qs ah` | Open the trade opportunities |
| `/qs way` | Waypoint to the cheaper vendor of the last tip |
| `/qs recipe 20 12345` | Add the reagents for 20 crafts (Retail: with the recipe ID) |
| `/qs options` | Open the game's options entry |
| `/qs alt` / `ctrl` / `shift` | Set the modifier key |

Items without a saved amount buy a full stack (max. 20) on their first Alt-click and are added to the list.

## Installation
- **CurseForge:** install via the CurseForge app, or
- **Manually:** copy the `QuickStack` folder (it must contain `QuickStack.toc` directly) into the `Interface/AddOns` folder of your game version (Retail or Forever) inside your World of Warcraft installation

If the game says *Incompatible* or *Out of date*, tick **Load out of date AddOns**.

## Contributing and support
See [CONTRIBUTING.md](CONTRIBUTING.md) for translations and the code layout, and [SUPPORT.md](SUPPORT.md) for questions.

## Reporting bugs
Open an [issue](https://github.com/sjeutes93/QuickStack/issues) and paste the report from the **Bug Report** tab in the menu. Lua error text (e.g. from BugSack) helps a lot.

## Project layout
| Path | Purpose |
|---|---|
| `QuickStack.toc` | Addon metadata, supported game versions, file list |
| `Locales/` | Translations, one file per language |
| `Core.lua` | Constants, helpers, profiles, debug log, error capture |
| `UI.lua` | UI building blocks in the native WoW look |
| `Buying.lua` | Buying logic and vendor clicks |
| `Prices.lua` | Price tracking, price table, tooltip prices |
| `Stats.lua` | Statistics: purchases and detected vendor sales |
| `Launcher.lua` | Minimap button, LibDataBroker / LibDBIcon |
| `Menu.lua`, `Pages/` | Menu window and its pages |
| `Options.lua` | Entry in the game options, key binding |
| `Update.lua` | Update notice |
| `Events.lua` | Events and slash commands |
| `Bindings.xml` | Key bindings for the menu and Buy All |
| `.pkgmeta` | Settings for the CurseForge packager |
| `.github/` | Release workflow, issue and pull request templates |

## Update notice
Addons cannot access the internet, so QuickStack users exchange their version number through addon messages in guild, party and raid. Set `DOWNLOAD_URL` at the top of `Core.lua` to the page that should be shown in the notice.

## Releasing
Push a tag such as `v1.1.0`. The workflow packages the addon and creates a GitHub release. For automatic CurseForge uploads, add the `CF_API_KEY` secret and the `X-Curse-Project-ID` line to the `.toc`.

## License
[MIT](LICENSE)

---

# 🇩🇪 Kurzfassung

QuickStack kauft beim Händler mit **Alt + Linksklick** die Menge, die du pro Item einstellst (Regler 1-20). Menü über den Minimap-Button oder `/qs`. Neue Items trägst du mit dem ersten Alt-Klick ein oder ziehst sie aus den Taschen ins Menü. Fehler meldest du über den Reiter **Bug melden** oder ein [GitHub-Issue](https://github.com/sjeutes93/QuickStack/issues).
