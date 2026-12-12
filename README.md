# Nyte Prof

A profession suite in the Nyte look, for WoW: Forever. Part of the Nyte UI suite (Nyte Frames, Nyte Bags, Nyte Lyte). Styling, settings, movers and profiles come from the embedded NyteCore, so Nyte Prof is one download.

Every profession is a plug-in: Enchanting, Alchemy, Blacksmithing, Engineering, Leatherworking, Tailoring, Jewelcrafting (if the client has it), Cooking, First Aid and Mining smelting all get the recipe browser and crafting customers. Herbalism, Mining and Skinning get a gathering guide. The Farming tracker covers everything you loot, fish included.

## Prices
Nyte Prof works on its own. Open the Auction House and it scans it. The **Scan prices** button on top of the Auction House shows the progress and scans again (Blizzard allows one full scan every 15 minutes; `/prof scan` does the same), separately for your faction's AH and the neutral one. It remembers what vendors sell materials for whenever you visit a merchant, and values disenchants from the standard tables.

With [Goonberg Terminal](https://www.curseforge.com/wow/addons/goonberg-terminal) installed, Nyte Prof reads Goonberg's prices instead and doesn't scan (Goonberg adds guild scans, daily prices and disenchant results it learns from yours).

## Market: disenchant deals
- Opens with the Auction House, docked beside it (and beside Goonberg's window).
- Every disenchantable listing in one list: the cheapest buyout, the expected disenchant value (minus the AH cut, which you can turn off), and the profit in gold and percent.
- Colored from green (buy it: under its disenchant value) through yellow (about break-even, within ±10% by default) to red (you'd lose money).
- Nothing is hidden by default. Use **Hide red** or **Green only**, and click a column header to sort.
- Each row shows how old its price is, with old prices flagged. It also says where the price came from: your scan, a guildmate's, Goonberg Data's daily prices, or an import.
- Hover a row to see what it disenchants into. Click it to search for it on the AH; you buy it yourself. Shift-click to link it in chat.

## Customers: crafting requests
- A player whispers or writes in party or guild chat (say and yell are off unless you turn them on) a profession keyword plus a recipe link: **Ench**, **BS**, **Tailor**, **Alch**, **LW**, **Engi**, **Cook** and more (keywords can be changed per profession). For crafted items, a link to the item itself works too. Nyte Prof queues it and invites them.
- Requests for recipes you don't know are skipped once you've opened that profession (that's when Nyte Prof reads your recipes), and professions you don't have are ignored.
- The queue shows the materials you have and need, and what they cost. Mark each customer **I supply** or **They supply**; it's remembered.
- Typed names work in whispers too: "ench crusader", "ench bracer minor health", "bs copper chain". When more than one recipe matches, Nyte Prof whispers back "Which one?".
- "Can you enchant this [item]?" (the keyword plus an item link, in a whisper) gets the enchants you know for that slot, best first: ones that match the item's own stats (Intellect on an Intellect staff), then the stronger rank, then the pricier. A two-hander gets 2H Weapon and Weapon enchants. They answer with a number or a name.
- Each new request gets a whisper back with the materials and what they're worth at market prices, for example "Enchant Weapon - Crusader: 4x [Large Brilliant Shard] 3g 20s, ... About 9g." The queue window stays closed; chat tells you about the request.
- Short-changed? If a trade brings only part of the materials, they're whispered "Still need: 2x [Large Brilliant Shard] for ..." (and you see it in chat). Nyte Prof adds up the materials over every trade for that request.
- When you supply the materials, the gold they put in the trade must cover them. If it doesn't once they accept (or once the enchant / item is in), a **Warning: Losing money on this trade** pop-up shows what the materials are worth and what they put in. Close it with **Got it**.
- After any trade, chat says what you got ("Received 4x [Large Brilliant Shard] from Bob"), and whether that was every material for their request.
- Enchants: when they trade you again with their item in "Will not be traded", the recipe's icon pops up on your screen. Click it, then their item if the cursor is still waiting. Right-drag the icon to move it. Nyte Prof never casts on its own.
- **Advertise**: one click (in the Recipes window or the customer queue, or `/prof ad`) posts your ad in Trade chat. Write your own text in `/nyte` > Prof, per profession, with raid icons and these fill-ins: `%prof%` (the clickable profession link that shows your recipes, saved each time you open the profession; `%profname%` for just the name), `%link%` (your first favorite recipe's link), `%links%` (all favorites' links that fit), `%list%` (their short names), `%kw%` (the request keyword). Example: `{moon} Nyte {purple} Lyte {star} %prof% {star} %link% get %list% here`. Favorite recipes in the Recipes window to choose what goes in. Shift-click Advertise to preview it; it can be posted once every 30 seconds. **Whisper ad** asks for a name (your target's is filled in, or shift-click their name in chat) and whispers the ad to them.
- Crafted items: click **Craft** once to make it, then **Put in trade** when they open a trade.

## Browser: recipe window
- Opens beside any profession window (Blizzard's window keeps working), or anytime with `/prof browser`.
- **Replace Blizzard's profession window** (`/nyte` > Prof, off by default): the recipe window takes its place. Closing it closes the profession; **Blizzard window** in its title bar brings Blizzard's back until you close the profession.
- Craft any number with the box beside **Craft**. Enchants get an item slot: pick up the item (bags or character window), click the slot, then **Enchant**. Requirements (anvil, rod...) and cooldowns show while the profession is open, and the skill updates live. The small icons at the top switch between your professions, and the bar beside the name fills with your skill.
- Search by name, effect or stat as you type. Filter by slot or type, what you can make now, skill-ups or favorites.
- See the materials you have and need and what one costs to make (vendor materials at the vendor price). Recipes that make an item also show what it sells for after the AH cut and the profit, sortable.
- Craft one, Craft all, Link, Favorite or Add to list.
- With **Skill-ups** on, the cheapest skill point comes first.

## Shopping list
- **Add to list** on any recipe in the browser (shift-click adds 5). The list adds up every material, shows what you're missing and what buying it costs, and notes the ones you make yourself.
- Opens on the left of the Auction House when something is missing. Click a material to search for it.
- **Craft next** makes what your materials allow, and each craft comes off the list.

## Gathering guide: Herbalism, Mining, Skinning
- For the gathering professions you have, the profession window shows a guide instead of recipes: everything you can gather, in skill order, colored for your skill. Orange always gives a skill-up, yellow often, green seldom, grey never, red needs more skill. Also `/prof gather` (or `/prof herb`, `/prof mining`, `/prof skinning`).
- The line at the top says where to level at your skill.
- Click one for its zones: best for leveling first, then where else it's found (with their levels, and the zone you're in marked). Also when it changes color, and its price.
- The trainer steps are in the list where you need them (Journeyman at 75, Expert at 150, Artisan at 225). Click one for your side's trainers and the skill you can learn it from.
- **Recipes** in the title bar switches to the recipes the profession has (smelting, camp items), **Guide** back.

## Farming: gold per hour
- `/prof farm` counts the materials you loot (herbs, ore, leather, cloth, fish), what they're worth on the AH and your gold per hour. Breaks of 5 minutes or more don't count against you.

## Pattern hunt
- `/prof hunt` and shift-click the pattern you're farming for. A small window counts your kills (and your party's) and corpses looted until it drops, then shows how many each drop took.
- **Only this mob** counts just the mob you have targeted. Stop and come back later: the counts are kept.

## Commands
- `/prof`: open or close your profession (the one you used last; `/nyteprof` works too)
- `/prof de`: the disenchant deals window (also the **Disenchant deals** button in Enchanting's recipe window)
- `/prof ad [profession]`: post your ad (`/prof ad preview` shows it only to you)
- `/prof status`: where prices come from and how fresh they are
- `/prof scan`: scan the open Auction House now (only without Goonberg Terminal)
- `/prof customers`: the customer queue
- `/prof fake [keyword] [recipe link]`: a test request
- `/prof browser`: the recipe browser
- `/prof list`: the shopping list
- `/prof gather`: the gathering guide (`/prof herb`, `/prof mining`, `/prof skinning`)
- `/prof farm`: the farming tracker
- `/prof hunt [item link]`: count kills until it drops (`hunt mob`, `hunt stop`, `hunt reset`)
- `/prof recipes`: which recipes Nyte Prof has read
- `/prof log`: turn the test log for bug reports on or off (off by default, saved on your PC only)
- `/prof options`: settings (also in `/nyte`, Prof tab)

MIT licensed.
