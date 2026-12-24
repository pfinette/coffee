# Coffee

> I built Coffee for my own use. It has no releases, no support and no roadmap. Fork it freely.

![Coffee with one bag opened to rate it](assets/screenshot.png)

Coffee is a small macOS log for espresso beans, built around the one number worth remembering: where you set the grinder. The bags you're drinking sit at the top with their setting in large orange type. Every bag you've had sits below with its tasting notes, your verdict and the setting you landed on.

When a new bag arrives, paste a link to it. DeepSeek reads the roaster's page for the process, origin, roast and tasting notes, and Coffee suggests a starting grind from the bags in your log that are most like it.

## How it works

- **The shelf.** Bags you're drinking now sit at the top. Their grind setting is the largest thing in the window.
- **Ratio.** Each bag can carry its shot ratio, such as 1:2.5, shown beside the grind. Type it as 1:2.5 or 2.5. A new bag picks it up from the roaster's espresso recipe when the page has one.
- **Earlier bags.** Everything else sits below, one per row, sorted by grind, rating or newest. A star marks a Standout, a dot marks Again and a dash marks Pass.
- **Edit in place.** Click a bag to open it. The setting becomes a field, Return saves it, ↑ and ↓ step it one click on the dial (8.3, 8.4, 9.0), Pass, Again and Standout take a click to rate, a pass can say why (flat, wild, sour, muddy), and a notes line holds your comment. Esc closes it.
- **New bag (⌘N).** Paste a link or the bag's description. DeepSeek pulls out the facts, and Coffee shows a starting grind with a one-line reason, such as "Start near here. Like Peru Cajamarca (8.3), Guatemala Antigua (9.0)." When nothing in the log is close, it says the number is a guess.
- **It learns from misses.** Each bag keeps the setting Coffee suggested. Half the average gap between suggestions and the settings you dialed in shifts later suggestions.
- **A command line too.** The `coffee` command reads and writes the same file, so scripts and AI assistants can log a bag or read the whole log.

## How the suggestion works

The model only reads. The grind comes from your own log. Coffee takes the three closest bags you've dialed in, weighted by how alike they are and by your verdict. A pass counts least, because a pass often means the bag was never dialed right. Closeness counts the process (washed, honey, natural, anaerobic, co-ferment), the origin, decaf, roast level and roaster. The math runs in clicks, because the dial has five per number (8.0 to 8.4, then 9.0), so every suggestion is a setting the grinder has. Freshness and the weather still move the dial, so treat the number as a place to start.

## Install

Coffee is build-only. There is no download, so you build it on your own Mac as [Build](#build) describes. It needs macOS 15 Sequoia or later.

## Setup

The log lives in `~/.config/coffee/coffees.json`, which Coffee creates on first use. Set `COFFEE_DATA` to keep it somewhere else.

Reading a bag uses DeepSeek V4.1 Flash and needs a [Fireworks](https://fireworks.ai) API key in the Keychain. This prompts for the key, so it never lands in your shell history:

```sh
security add-generic-password -s fireworks -a coffee -w
```

Without a key, everything else works and New bag says the key is missing. `FIREWORKS_API_KEY` in the environment works too. Reading a bag sends the page's product text to Fireworks' US-only endpoint.

## Command line

```
coffee [list] [--json]           every bag, shelf first; --json adds suggestions
coffee new <link|text> [--dry]   DeepSeek reads the bag, a starting grind is suggested,
                                 the bag goes on the shelf
coffee add --coffee C --origin O --process P [...]
coffee grind <bag> <setting>     record the dialed-in setting
coffee ratio <bag> <ratio>       record the shot ratio, as 1:2.5 or 2.5
coffee rate <bag> <verdict> [reasons] [notes]
                                 rate it: pass, again or standout. A pass can add
                                 flat, wild, sour or muddy before the comment.
coffee note <bag> <text>         replace the comment
coffee set <bag> --field value   correct a bag's facts or tasting notes
coffee shelf <bag> [--off]       put a bag on the shelf or take it off
coffee rm <bag>                  delete a bag
coffee path                      print the data file's path
```

`<bag>` is any unique part of the name. `coffee help` lists every option.

## Build

Requires Xcode or the Command Line Tools with Swift 6.

```sh
git clone https://github.com/pfinette/coffee.git
cd coffee
./install.sh              # builds the app and the coffee command, then installs both
./install.sh --build-only # stops at target/bundle.noindex/Coffee.app
```

`install.sh` puts the app in `/Applications/Werkzeuge` and the command in `~/.local/bin`. Set `APPS_DIR` to install the app somewhere else.

## Font

The window is set in Akkurat when it's installed, as in the screenshot. Akkurat is a paid font, so the repo doesn't carry it, and Macs without it get the system font.

## License

MIT. No dependencies beyond Apple's frameworks. The icon is the Phosphor `coffee-bean` glyph (MIT).
