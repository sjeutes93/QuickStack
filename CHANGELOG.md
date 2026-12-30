## 1.15.0

- Support the current Retail patch 12.1.7. The previous version was still marked for 12.0.0.
- New: restock reminder. Ten seconds after login one chat line lists "top up" items below their target. It stays quiet when nothing is missing. Switch it off in the settings.
- Recipes on Retail: reagents that only differ in quality use the lowest tier automatically, so the Add reagents button works without an extra command. Add a number to choose another tier. Currency reagents no longer stop the import.
- Fix wrong prices and made-up price changes when a vendor lists the same item more than once. Buy All uses the cheapest offer in stock.
- Fix purchases being blocked until you left the vendor when the confirmation window could not open.
- Fix free slots in the reagent bag being counted for items that do not fit in it.
- Fix sales missing from the statistics when you bought something at the same moment, and sales being counted after leaving the vendor.
- Fix suggested amounts: they now use the whole order instead of its last stack.
- Fix the group message error in raid and group finder groups. Ignore made-up version numbers in the update notice.
- Bug reports count repeated errors instead of storing them ten times. Settings export includes the minimap position when LibDBIcon is used.
- The minimap tooltip lists up to 12 missing items in alphabetical order. Skipped items no longer trigger the supply warning.

## 1.14.1

- Vendor tips now show quantity, purchase cost, auction price per item, fee and estimated net profit per bundle. Select 5% or 15% in /qs ah.
- Review lower-risk offers first. QuickStack warns when Auctionator's latest daily peak reaches 20 units. Unknown supply prevents a green recommendation. Supply alone cannot predict sales.
- Recheck the fee and risk rating before a manual purchase.
- Fix the duplicate QuickStack key binding header while keeping both shortcuts.

## 1.14.0

- Spot up to three potential resales when you visit a vendor, even with an empty shopping list. Click a tip to compare that vendor's offers.
- Open Trade opportunities with /qs ah to review vendors visited in the last 90 days. Set a minimum profit in gold per bundle.
- Compare the bundle cost, estimated auction value, profit after a 5% fee and percentage return on cost. Check price age and the regional TSM sale rate where available.
- Buy one vendor bundle manually. QuickStack checks the offer again and respects your visit budget, price caps and confirmation threshold. Tips never trigger purchases or add items to your restock list.

## 1.13.0

- Open the cart with /qs cart. Prioritize favorites, skip individual items and turn past purchases into restock targets.
- Set a gold limit per vendor visit. Automatic restocking is off by default. Enable it for individual targets to refill them when you open a vendor outside combat.
- Compare vendor prices with Auctionator or TradeSkillMaster, review recent price changes and see estimated reputation discounts where available.
- Plan stops using the lowest recorded price for each item. Check missing supplies and estimated costs from the minimap.
- Try the compact vendor panel, dark theme and updated item icons. Assign Buy All in WoW's key bindings.
- Link profiles to specializations and transfer settings and shopping lists between installations.

## 1.12.0
- Queue one stack at a time. Verify item and money changes before tracking purchases. Stop on timeout, partial delivery or changed offers. Skip non-coin offers.
- Show a budget-aware total. Allow space in partial stacks and matching specialty bags.
- Search by name or ID, sort by need, filter by category, and scale the menu from 70% to 120%.
- Show missing supplies at the minimap and add recipe ingredients from the profession window.
- Prefer nearer vendors for equal savings where map data is available. Ignore quotes older than 90 days and remove quotes older than 180 days on load.
- Reduce repeat scans and debug logging. Validate version messages. Update all five translations.

## 1.11.1
- Recheck pending purchases before confirmation and cancel on vendor changes.
- Keep price limits in copied profiles and restore English fallback for missing translations.

## 1.11.0
- Compare needed items shared by vendors. Best saving of at least 10% and 1 silver, quotes up to 90 days old. Click the tip or use /qs way for TomTom, map or coordinates.
- Open a profession. Retail /qs recipe 20 12345 uses recipe ID 12345 for 20 crafts. Append 1 to choose the first reagent in each multi-choice slot. Classic with legacy trade skill API /qs recipe 20 uses the selected recipe.
- Required materials become restock targets in the active profile. Higher targets remain. Fixed amounts switch to target mode. No automatic purchase.

## 1.9.0
- New: "Statistics" tab. It shows what you bought with QuickStack (quantity, total, average price) and at which vendors and zones, what you sold to vendors, and the balance. Sorting by spending or name, and a reset button that asks for a second click
- Sales to vendors are detected from the change in your bags and your gold while a vendor window is open. Auction house sales are not included
- The menu is wider to fit six tabs; long tab names in some languages were shortened

## 1.8.0
- New: free bag space is checked before buying. If the purchase does not fit, QuickStack buys only what fits and tells you (can be switched off in the settings)
- New: optional maximum price per item. QuickStack does not buy an item above its limit, and the price table marks it as "over limit"
- New: "Buy all" prints a short summary (items bought, total cost and what was skipped and why)
- New: export and import keep the price limits (older export codes still work)
- Improved: the menu is taller so everything fits

## 1.7.0
- New: "Buy all" button on the price table next to the vendor window. It buys every item on your list that this vendor sells, up to your amounts and your gold, and asks once if the total is above your confirmation limit
- New: hint in the chat when a listed item is clearly cheaper (15% or more) at another vendor you have visited. Can be switched off in the settings
- New: option to count the items in your bank when topping up
- Improved: the menu is taller, so the settings fit and the lists show more rows

## 1.6.0
- New: the bug report now contains recent QuickStack errors, a short debug log and a list of other relevant addons. A "Clear log" button empties them
- New: debug mode in the settings shows purchase details in the chat
- Errors are captured without hiding them from other error displays such as BugSack
- Under the hood: the code is split into modules and the translations live in one file per language, so they are easier to maintain and improve (no change for players)

## 1.5.0
- New: entry in the game's options window (Esc > Options > AddOns > QuickStack) with the most important settings and a button to open the menu. Also available with /qs options
- New: uses LibDataBroker and LibDBIcon when they are available, so the button also appears in minimap button collections and broker displays; otherwise QuickStack keeps its own minimap button

## 1.4.0
- New: in-game update notice. When another QuickStack user with a newer version is in your guild, group or raid, you get a message with the download link, and the menu shows a hint until you update. Can be switched off in the settings.

## 1.3.0
- New: "Top up to" mode: buy only what is missing to reach a target amount in your bags
- New: amounts above 20, type any number up to 1000 (large amounts are bought in stack-sized steps)
- New: profiles per character, with create, duplicate and delete
- New: export and import of your item list
- New: optional confirmation before expensive purchases
- New: number of items already in your bags is shown in the list
- New: price table shows the price for the amount you buy, how old the comparison is and how much you save
- New: key binding to open the menu (Key Bindings > AddOns)
- New: French, Spanish and Russian translations
- Improved: minimap button follows square and other non-round minimaps

## 1.2.0
- New: price table next to the vendor window for the items on your list, with a comparison to the cheapest vendor you have seen (for example a capital city with a reputation discount)
- New: "Prices" tab in the menu with all recorded vendors per item
- New: price lines in item tooltips (can be switched off in the settings)
- Fixed: the X button in the top right corner now reliably closes the menu
- Improved: classic WoW icon frames around items and a native delete icon

## 1.1.0
- New: draggable minimap button that opens the QuickStack menu
- New: menu in the native WoW look (dialog frame, panel buttons, slider bars)
- New: set the purchase amount (1-20) per item with a slider; saved per account
- New: items are added automatically on first Alt-click, or by dragging them from your bags
- New: settings tab (modifier key, auto-add, minimap button)
- New: bug report tab that creates a copyable report
- /qs now opens the menu

## 1.0.0
- Initial release: Alt + Left-click buys a full stack at a vendor
