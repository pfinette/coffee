# Dial

A coffee log built around grinder settings. The bag on the shelf shows its setting large. A new bag gets a starting setting from the dialed bags most like it.

## Files

- `Sources/DialCore/Bag.swift`: the bag model and the JSON store
- `Sources/DialCore/Suggest.swift`: the grind suggestion (nearest neighbors)
- `Sources/DialCore/Reader.swift`: reads a product link or pasted text with Claude
- `Sources/dial/main.swift`: the `dial` command
- `Sources/DialApp/`: the window (hardware-ui quiet form after Dodo; orange marks only the shelf's settings)
- `install.sh`: builds and installs `Dial.app` to `/Applications/Werkzeuge` and `dial` to `~/.local/bin`

## Data

- One JSON file at `~/.config/dial/coffees.json`. `DIAL_DATA` points elsewhere, for tests and screenshots.
- Every change rereads the file, applies itself and writes atomically, so the app and the command never overwrite each other. The app rereads the file when it changes.
- Read the log with `dial list --json`. Bags not yet dialed carry a `suggestion`.

## Suggestion

- Distance between two bags adds up process (on a line from washed to co-ferment), origin (same country, then same region), decaf, roast and roaster.
- The three nearest dialed bags vote, weighted by closeness and rating. A low rating often means the bag was never dialed right.
- Each new bag stores what Dial suggested. Half the average miss shifts later suggestions.
- Confidence is low when the nearest bag is far off or the three disagree by more than a step.

## Claude

- Claude extracts facts only. The log does the math.
- Model `claude-opus-5-5`, effort low, structured output, server-side refusal fallback.
- Shopify shops (Perc) serve product data at the product path plus `.json`. Other pages are stripped to text.
- Credentials: keychain service `dial`, account `anthropic-api-key`, then `ANTHROPIC_API_KEY`, then an `ant auth login` profile.

```bash
security add-generic-password -s dial -a anthropic-api-key -w
```

## Dev

- `swift build && DIAL_DATA=/tmp/x.json .build/debug/DialApp` runs against a scratch log.
- `DIAL_THEME=light|dark` pins the theme for screenshots. `DIAL_OPEN=<name>` opens a bag at launch.
- `dial set <bag> --field value` corrects facts and tasting notes.
