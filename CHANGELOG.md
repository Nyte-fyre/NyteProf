# Changelog

## 0.5.1 (unreleased)
- The Customers queue no longer pops open by itself. A new request prints one chat line ("X asked for Y"); open the queue with `/prof customers`. It still opens on its own when you trade with a queued customer. "Open the queue on a new request" brings the old behavior back.
- Say and yell are no longer listened to by default (city chatter matched too often). Turn them back on in the settings.
- New requests get the materials whispered back with their market value ("1x [Large Brilliant Shard] 1g ... About 3g at market prices."), and a line saying to trade the materials, then trade again with the item.
- Typed requests without a link: "ench crusader" finds the recipe by name among yours. Several matches get a "Which one?" whisper.
- After a trade, chat says what you received and from whom, and whether it was every material for their request.
- "Still need: ..." whisper (and a chat line) when a trade brings only part of the materials. Materials add up over several trades.
- **Warning: Losing money on this trade** pop-up when you supply materials and the gold they put in doesn't cover them (shown once they accept, or once the enchant is in). Close it with **Got it**.
- Whispers no longer say "item 7078" for items the game hadn't loaded yet: Nyte Prof loads your recipes' materials at login and waits for any missing ones (up to 3 seconds) before whispering.
- Answers to "Which one?" (a number or part of the name) finish the request without the keyword. Plurals like "bracers" match.
- Recipe window: option to **replace Blizzard's profession window** (off by default for now). Blizzard's stays open but invisible, so crafting works; closing the recipe window closes the profession, and a **Blizzard window** button brings it back.
- Recipe window: hover the picture on the right for the item's tooltip.
- Recipe window: a count box beside Craft, an item slot for enchanting your own gear, requirements (anvil, rod...) and cooldowns, a live skill level, and small icons that switch between your professions. Your skill is a bar that fills up, in the profession's color. Recipe colors update after a skill-up.
- Tooltips on the less obvious buttons; Escape closes the customer queue.
- Safety: at most 10 automatic whispers in 10 seconds; typed recipe names (no link) only count in whispers; text echoed back to a customer is cleaned and cut short.
- "Can you enchant this [item]?": the enchants you know for that item's slot are whispered back, best first (matching the item's stats, then rank, then price). A number or name picks one.
- The ad's `%prof%` is now the clickable profession link ([Enchanting]) that shows players your recipes. It's saved whenever you open the profession; `%profname%` gives the plain name.
- **Whisper ad** button: a small pop-up asks for the name (your target's is filled in, or shift-click their name in chat); Enter or Send whispers them the ad.
- Fixed: with "Replace Blizzard's profession window" on, Blizzard's window could come back with a border stretched across the screen.
- **Gathering guide** for Herbalism, Mining and Skinning (`/prof gather`): inside the profession window, for the ones you have: every herb, vein and beast level by skill, colored by whether it still gives skill-ups, and where to level now; click one for its zones. Trainer steps sit in the list where you need them, with your side's trainers. (`/prof gather` used to open the farming tracker: that's `/prof farm`.)
- **Goonberg Terminal is optional now.** Without it, Nyte Prof scans the Auction House itself when you open it (one full scan every 15 minutes, `/prof scan`), saves prices per faction and neutral AH, remembers vendor prices, and values disenchants from the standard tables. With Goonberg installed, it reads Goonberg as before and never scans. Setting: "Scan the AH when it opens".
- `/prof` now opens (or closes) your profession window, the one you used last. The disenchant deals window moved to `/prof de` and a **Disenchant deals** button at the bottom of Enchanting's recipe window.
- New **Advertise** button (Recipes window, customer queue, `/prof ad`): posts your own ad text to Trade chat in one click. Fill-ins put your favorite recipes' links and names in, raid icons like {star} work, and it's cut to fit the chat limit. Shift-click to preview.
- While you trade with a queued customer, the recipe's icon pops up on screen. Click it to enchant their item (or craft / put the item in the trade). Right-drag to move it.

## 0.5.0 (unreleased)
- New Shopping list (`/prof list`): click **Add to list** on a recipe in the recipe browser (shift-click adds 5). The list puts every material together with have / need, what the missing ones cost (vendor materials at the vendor price) and how many more are in your bank, and marks materials you make yourself (bars, cloth...) with the recipe.
- The list opens on the Auction House's left side when something is missing. Click a material to search for it, shift-click to link it.
- **Craft next** opens the right profession and makes what your materials allow. Every craft of a recipe on the list takes one off, wherever you craft it.
- New Farming tracker (`/prof farm`): counts the materials you loot (herbs, ore, leather, cloth, fish and other trade goods), what they're worth after the AH cut, and gold per hour over the time you were actually farming (gaps of 5 minutes or more don't count). Has Pause and Reset, and is kept across reloads. Settings: open on loot, count every item, value before or after the cut.
- New Pattern hunt (`/prof hunt [item link]`): counts the mobs you and your party kill until that pattern (or plans, or any item) drops, then how many each drop took, with an average. It also counts corpses looted, and that count is used when the client doesn't send kill lines. **Only this mob** (or `/prof hunt mob`) counts just your target's kind. The hunt is kept across sessions; `/prof hunt stop` and `reset`.
- Browser: with **Skill-ups** on, the cheapest skill point comes first. Each recipe shows roughly what a point costs (orange always gives one, yellow usually, green rarely).

## 0.4.0 (unreleased)
- Every profession is now plugged in: Alchemy, Blacksmithing, Engineering, Leatherworking, Tailoring, Jewelcrafting (when the client has it), Cooking, First Aid and Mining (smelting), plus Herbalism, Skinning and Fishing as gathering professions without a recipe window.
- Customers works for crafted items: "bs [recipe]" or "bs [the item]" (also tailor, alch, lw, engi, cook, jc). One button crafts it (no trade needed), then puts it in the trade window once they open one. Done when the trade completes.
- Requests only count for professions this character has read, and a link of another profession ("ench [Blacksmithing: ...]") is ignored.
- Keywords can be changed per profession in the settings (Keywords for dropdown).
- Browser: material costs now use Goonberg's crafting prices (the vendor price when an NPC sells it cheaper). Recipes that make an item show what it sells for after the AH cut and the profit, with a sortable Profit column. New Craft all button.
- Recipes now also save the item they make (open each profession window once to update).
- `/prof fake bs [link]` picks the profession by keyword.

## 0.3.0 (unreleased)
- New Browser module: a recipe window that opens docked beside the profession window (or anytime with `/prof browser`, from your saved recipes). Blizzard's window stays as it is, as the fallback.
- Instant search by name, effect or stat (every word must match). Filters: slot, Can make, Skill-ups (orange and yellow), Favorites. Click a column header to sort by recipe, slot, how many you can make, or cost.
- Each recipe shows its skill-up color, the materials you have and need, and the cost to make one from Goonberg prices. It has Craft (Enchant), Link and Favorite buttons. Craft opens the profession first when it's closed.
- Recipes now also save their icon, category, skill-up color and description (open the profession window once to update them).

## 0.2.0 (unreleased)
- Command is now `/prof` (`/nyteprof` still works).
- New Customers module: "Ench [recipe link]" in a whisper, party, guild, say or yell (not trade or general) queues a request and invites the player. Keywords can be changed in the settings.
- Recipes are read when you open the profession window, so requests for recipes you don't know are skipped (and can get an "I don't have that one" whisper, off by default). Formula item links work too.
- The queue shows each customer's materials (have / need from your bags, the cost from Goonberg prices) with an "I supply / They supply" toggle that's remembered per customer.
- When the customer opens a trade and puts their item in "Will not be traded", one click on the Enchant button casts the recipe onto it. The button opens the profession window first when it's closed.
- After the trade completes the request is marked done (optional "Done, thanks!" whisper). A cancelled trade puts it back to waiting.
- Spam guard (5 requests a minute per player), duplicate merging, combat-safe button.
- `/prof customers`, `/prof fake [link]` (a test request), `/prof recipes`.
- A session log (NyteProfLogDB) records requests, trades and casts, to check behavior after a test.

## 0.1.0 (unreleased)
- First build: the addon skeleton with NyteCore embedded, the profession registry (Enchanting first), and the Market module.
- Market: a disenchant deals window built from Goonberg Terminal's prices and disenchant estimates. It's color coded green to red with a configurable break-even band, has Hide red / Green only filters, sortable columns, price age and source, a breakdown tooltip, and click-to-search on the AH.
