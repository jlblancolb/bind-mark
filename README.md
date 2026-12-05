# BindMark

See at a glance which items in your bags are soulbound and which you can still trade or sell.

- **Soulbound:** violet sparkle in the corner and a soft violet glow
- **Bind on Equip / Bind on Use:** gold sparkle and glow (tradeable)
- **Account-bound:** blue sparkle and glow
- **Red wash on soulbound items** at the mailbox, the Auction House and in trade, so you see at once what you can't send (or fade them instead, or both)
- **Fade soulbound items everywhere** if you like, so tradeable items stand out

Works with **Bagnon** (bags, bank and offline characters) and Blizzard's own bags. Made for WoW Forever; also loads on Classic Era.

## Settings

Type `/bm`, or click BindMark in the minimap addon menu (right-click turns it on or off). Sample items at the top of the page show each change as you click.

## Commands

| Command | What it does |
| --- | --- |
| `/bm` | Open the settings page |
| `/bm status` / `/bm help` | Show current settings / list commands |
| `/bm on` / `/bm off` | Turn everything on or off |
| `/bm icon lock\|shard\|sparkle\|dot\|none` | Corner icon style (default: sparkle) |
| `/bm edge line\|glow\|pulse\|none` | Edge style: thin line, soft glow, pulsing glow (default: glow) |
| `/bm trading red\|fade\|both\|off` | Soulbound items at the mailbox, Auction House and trade (default: red) |
| `/bm fade` | Toggle fading soulbound items everywhere |
| `/bm soulbound\|boe\|bou\|account` | Toggle marks for one kind of item |

Offline bags (Bagnon's view of another character) only mark items that are always soulbound (Bind on Pickup, quest items) or account-bound; whether a Bind on Equip item was already equipped isn't saved.

## License

MIT
