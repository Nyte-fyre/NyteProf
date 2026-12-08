# Nyte Prof

A profession suite in the Nyte look, for WoW: Forever. Part of the Nyte UI suite (Nyte Frames, Nyte Bags, Nyte Lyte). Styling, settings, movers and profiles come from the embedded NyteCore, so Nyte Prof is one download.

Every profession is a plug-in: Enchanting, Alchemy, Blacksmithing, Engineering, Leatherworking, Tailoring, Jewelcrafting (if the client has it), Cooking, First Aid and Mining smelting all get the recipe browser and crafting customers. Herbalism, Skinning and Fishing are known to the suite but have no recipe window.

## Market: disenchant deals
Needs [Goonberg Terminal](https://www.curseforge.com/wow/addons/goonberg-terminal) for prices. Nyte Prof reads Goonberg's prices and disenchant estimates. It never starts an Auction House scan itself.

- Opens with the Auction House, docked beside it (and beside Goonberg's window).
- Every disenchantable listing in one list: the cheapest buyout, the expected disenchant value (minus the AH cut, which you can turn off), and the profit in gold and percent.
- Colored from green (buy it: under its disenchant value) through yellow (about break-even, within ±10% by default) to red (you'd lose money).
- Nothing is hidden by default. Use **Hide red** or **Green only**, and click a column header to sort.
- Each row shows how old its price is, with old prices flagged. It also says where the price came from: your scan, a guildmate's, Goonberg Data's daily prices, or an import.
- Hover a row to see what it disenchants into. Click it to search for it on the AH; you buy it yourself. Shift-click to link it in chat.

## Customers: crafting requests
- A player whispers, says, or writes in party or guild chat a profession keyword plus a recipe link: **Ench**, **BS**, **Tailor**, **Alch**, **LW**, **Engi**, **Cook** and more (keywords can be changed per profession). For crafted items, a link to the item itself works too. Nyte Prof queues it and invites them.
- Requests for recipes you don't know are skipped once you've opened that profession (that's when Nyte Prof reads your recipes), and professions you don't have are ignored.
- The queue shows the materials you have and need, and what they cost. Mark each customer **I supply** or **They supply**; it's remembered.
- Enchants: when they trade you and put their item in "Will not be traded", click **Enchant** once. Nyte Prof never casts on its own.
- Crafted items: click **Craft** once to make it, then **Put in trade** when they open a trade.

## Browser: recipe window
- Opens beside any profession window (Blizzard's window keeps working), or anytime with `/prof browser`.
- Search by name, effect or stat as you type. Filter by slot or type, what you can make now, skill-ups or favorites.
- See the materials you have and need and what one costs to make (vendor materials at the vendor price). Recipes that make an item also show what it sells for after the AH cut and the profit, sortable.
- Craft one, Craft all, Link or Favorite it.

## Commands
- `/prof`: open or close the deals window (`/nyteprof` works too)
- `/prof status`: what Nyte Prof sees in Goonberg's prices
- `/prof customers`: the customer queue
- `/prof fake [keyword] [recipe link]`: a test request
- `/prof browser`: the recipe browser
- `/prof recipes`: which recipes Nyte Prof has read
- `/prof options`: settings (also in `/nyte`, Prof tab)

MIT licensed.
