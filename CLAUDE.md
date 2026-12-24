# Coffee

A coffee log built around grinder settings. The bag on the shelf shows its setting large. A new bag gets a starting setting from the dialed bags most like it.

## Files

- `Sources/CoffeeCore/Bag.swift`: the bag model and the JSON store
- `Sources/CoffeeCore/Suggest.swift`: the grind suggestion (nearest neighbors)
- `Sources/CoffeeCore/Reader.swift`: reads a product link or pasted text with DeepSeek
- `Sources/coffee/main.swift`: the `coffee` command
- `Sources/CoffeeApp/`: the window (hardware-ui quiet form after Dodo; orange marks only the shelf's settings)
- `install.sh`: builds and installs `Coffee.app` to `/Applications/Werkzeuge` and `coffee` to `~/.local/bin`

## Data

- One JSON file at `~/.config/coffee/coffees.json`. `COFFEE_DATA` points elsewhere, for tests and screenshots.
- Every change rereads the file, applies itself and writes atomically, so the app and the command never overwrite each other. The app rereads the file when it changes.
- Read the log with `coffee list --json`. Bags not yet dialed carry a `suggestion`.
- `ratio` is grams out per gram in: 2.5 is a 1:2.5 shot. Pascal always doses 16 g, so the app shows only the ratio.
- `verdict` is pass, again or standout. A pass may carry `reasons`: flat, wild (too little or too much character), sour, muddy (too sharp or too heavy).

## Suggestion

- Distance between two bags adds up process (on a line from washed to co-ferment), origin (same country, then same region), decaf, roast and roaster.
- The three nearest dialed bags vote, weighted by closeness and verdict. A pass often means the bag was never dialed right.
- Each new bag stores what was suggested. Half the average miss shifts later suggestions.
- Confidence is low when the nearest bag is far off or the three disagree by more than a step.

## Reading a bag

- The model extracts facts only. The log does the math.
- DeepSeek V4.1 Flash on Fireworks' US-only endpoint, through its Anthropic-style Messages API: effort low, structured output.
- Shopify shops (Perc) serve product data at the product path plus `.json`. Other pages are stripped to text.
- Perc's espresso recipe ("Breville Espresso", dose and water or yield) sits only on the HTML page, so the reader fetches that too. The model returns dose and yield, and the code divides.
- Credentials: `FIREWORKS_API_KEY`, then keychain service `fireworks`, account `coffee`.

```bash
security add-generic-password -s fireworks -a coffee -w
```

## Dev

- `swift build && COFFEE_DATA=/tmp/x.json .build/debug/CoffeeApp` runs against a scratch log.
- `COFFEE_THEME=light|dark` pins the theme for screenshots. `COFFEE_OPEN=<name>` opens a bag at launch.
- `coffee set <bag> --field value` corrects facts and tasting notes.
