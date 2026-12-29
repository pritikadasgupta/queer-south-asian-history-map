# Queer South Asian history around the UK: a map demo

A working demo of an interactive map, built in response to the Queer South Asian Archive's call for people who can make interactive maps and data points.

This is an independent demo by Golapri Rose. It is not an official product of the archive or of Bishopsgate Institute.

Live page: <https://pritikadasgupta.github.io/queer-south-asian-history-map/>

The finished page is also in this repository as `docs/index.html`.

## What it shows

- 14 entries from the public record, each with one to three sources.
- Filters by kind of entry and by decade. The map, the list and the count all follow the filters.
- A location precision level on every entry: exact place, neighbourhood, or town or city.
- A plain list of every entry under the map, for screen readers, keyboards and print.
- An open data file of the published entries, `docs/entries-public.csv`.

## How it works

1. Entries live in one spreadsheet, `data/entries.csv`.
2. `R/prepare_entries.R` reads the spreadsheet and checks every row. The build stops with a list of problems if a row has no source, an unknown kind, coordinates outside the UK, or a link that is not https.
3. The same script rounds each location to its precision level and writes the text for each entry.
4. `index.qmd` draws the map with leaflet, adds the filters with crosstalk, and prints the list.
5. Quarto renders everything into one file, `docs/index.html`.

Adding an entry means adding a row and rendering again.

## The spreadsheet

| Column | What goes in it |
| --- | --- |
| `id` | A short unique name, lower case, no spaces. |
| `title` | The name shown on the map. |
| `type` | One of: Organisation, Club night, Heritage site, Archive or museum, Pride event, Story wanted. |
| `place_label` | The place in words, as it should be read. |
| `year_start`, `year_end` | Years. Leave both empty if unknown. Leave `year_end` empty if it is still going. |
| `date_note` | Optional wording that replaces the years, such as "Opened 5 May 2022". |
| `lat`, `lon` | Coordinates. For neighbourhood and city entries, enter the centre of the area, never an address. |
| `precision` | `venue`, `neighbourhood` or `city`. |
| `coord_source` | Where the coordinates came from. |
| `summary` | Two to four plain sentences. |
| `source_1_label`, `source_1_url` | The first source. Required. |
| `source_2_...`, `source_3_...` | Optional second and third sources. |

To add a kind of entry, add it and its colour to `entry_types` at the top of `R/prepare_entries.R`.

## How location is handled

| Level | Published coordinates | Drawn as |
| --- | --- | --- |
| `venue` | As entered | A dot |
| `neighbourhood` | Rounded to 2 decimal places, about 1 km | A dot with a halo, and an 800 m ring |
| `city` | Rounded to 1 decimal place, about 10 km | A dot with a halo, and a 6 km ring |

The rounding happens in R before the page is built. The page and the public CSV never contain a finer location than the level allows.

Every entry in this demo is a public place, so the working spreadsheet is safe to publish here. A live archive with personal stories would keep the working spreadsheet private and publish only `docs/`.

## Build it

You need R, Quarto, and these R packages: `leaflet`, `crosstalk`, `htmltools`, `readr`, `dplyr`.

```r
install.packages(c("leaflet", "crosstalk", "htmltools", "readr", "dplyr"))
```

Then, from this folder:

```sh
quarto render
```

Built and tested with R 4.3.3, Quarto 1.11.10, leaflet 2.2.3 and crosstalk 1.2.1.

## Publish it

1. Push this folder to a GitHub repository.
2. In the repository, go to Settings, then Pages.
3. Under "Build and deployment", choose "Deploy from a branch", then the `main` branch and the `/docs` folder.
4. The page appears at `https://<username>.github.io/<repository>/`.

## To do

- Check the four hand-placed coordinates against a street map. They are marked `placed by hand` in the `coord_source` column: Shakti at London Friend, the Black Lesbian and Gay Centre plaque, Club Kali at The Dome, and the My Beautiful Laundrette plaque.
- Read each summary against its sources once more.

## Known gaps

- No entries from Scotland, Wales or Northern Ireland.
- Dots on the map cannot be reached with the keyboard. The list under the map carries the same content and can.
- The basemap uses OpenStreetMap's standard tile server, which is fine for a demo. A live site should choose a tile host and follow its terms.

## Licence

- Code: MIT. See `LICENSE`.
- Entry summaries and the data files in `data/` and `docs/`: CC BY 4.0. Credit Golapri Rose.

## Credits

- Entry facts come from the sources linked on each entry. Summaries are written fresh and do not copy source text.
- Map data and tiles: OpenStreetMap contributors, ODbL.
- Typeface: Anek Latin by Ek Type, SIL Open Font License. The licence is in `fonts/OFL.txt`.
- Mapping: Leaflet and the R packages leaflet and crosstalk.
