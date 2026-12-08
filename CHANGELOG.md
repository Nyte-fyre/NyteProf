# Changelog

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
