# Nyte Prof

A profession suite in the Nyte look, for WoW: Forever. Part of the Nyte UI suite (Nyte Frames, Nyte Bags, Nyte Lyte). Styling, settings, movers and profiles come from the embedded NyteCore, so Nyte Prof is one download.

Enchanting comes first. More professions will be added one at a time.

## Market: disenchant deals
Needs [Goonberg Terminal](https://www.curseforge.com/wow/addons/goonberg-terminal) for prices. Nyte Prof reads Goonberg's prices and disenchant estimates. It never starts an Auction House scan itself.

- Opens with the Auction House, docked beside it (and beside Goonberg's window).
- Every disenchantable listing in one list: the cheapest buyout, the expected disenchant value (minus the AH cut, which you can turn off), and the profit in gold and percent.
- Colored from green (buy it: under its disenchant value) through yellow (about break-even, within ±10% by default) to red (you'd lose money).
- Nothing is hidden by default. Use **Hide red** or **Green only**, and click a column header to sort.
- Each row shows how old its price is, with old prices flagged. It also says where the price came from: your scan, a guildmate's, Goonberg Data's daily prices, or an import.
- Hover a row to see what it disenchants into. Click it to search for it on the AH; you buy it yourself. Shift-click to link it in chat.

## Commands
- `/nyteprof` (or `/nprof`): open or close the deals window
- `/nyteprof status`: what Nyte Prof sees in Goonberg's prices
- `/nyteprof options`: settings (also in `/nyte`, Prof tab)

## Coming next
- Customers: "Ench [recipe]" in a whisper, party, guild or say/yell invites the player and opens a queue with a one-click enchant on the trade window.
- Browser: a searchable enchanting window.

MIT licensed.
