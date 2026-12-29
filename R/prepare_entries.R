# prepare_entries.R
# Turns the spreadsheet (data/entries.csv) into what the page shows.
#
# Three jobs:
#   1. read_entries()    read the spreadsheet with fixed column types
#   2. check_entries()   stop the build if a row is incomplete or looks wrong
#   3. publish_entries() coarsen each location to its precision level and
#                        build the text the map and the list both use
#
# Nothing here draws the map. index.qmd does that.

library(readr)
library(dplyr)
library(htmltools)

# ---- Settings ---------------------------------------------------------------

# Kinds of entry, in the order the page lists them, with the map colour of each.
# The colours were checked against each other for the three common kinds of
# colour blindness. "Story wanted" is drawn hollow, so it does not rely on hue.
entry_types <- c(
  "Organisation"      = "#C2185B",
  "Club night"        = "#F2A900",
  "Heritage site"     = "#00838F",
  "Archive or museum" = "#3F3D9E",
  "Pride event"       = "#7FC8F8",
  "Story wanted"      = "#FFFFFF"
)

# How exactly a location is shown.
#   digits   decimal places kept in the published coordinates
#   ring_m   radius in metres of the ring drawn round the point (0 = no ring)
#   shown_as wording used on the page
precision_levels <- tibble::tribble(
  ~precision,      ~digits, ~ring_m, ~shown_as,
  "venue",         5,       0,       "Exact place",
  "neighbourhood", 2,       800,     "Neighbourhood, within about 1 km",
  "city",          1,       6000,    "Town or city, within about 10 km"
)

# A loose box round the UK. A point outside it is almost always a typing slip.
uk_box <- list(lat = c(49.8, 60.9), lon = c(-8.7, 1.8))

undated_label <- "Ongoing or undated"

# ---- 1. Read ----------------------------------------------------------------

read_entries <- function(path = "data/entries.csv") {
  read_csv(
    path,
    col_types = cols(
      year_start = col_integer(),
      year_end   = col_integer(),
      lat        = col_double(),
      lon        = col_double(),
      .default   = col_character()
    ),
    na = c("", "NA")
  )
}

# ---- 2. Check ---------------------------------------------------------------

# Returns the entries unchanged if every check passes.
# Otherwise stops and lists every problem by row id, so they can be fixed in
# one pass through the spreadsheet.
check_entries <- function(entries) {
  problems <- character()
  flag <- function(bad, message) {
    if (any(bad)) {
      ids <- ifelse(is.na(entries$id[bad]), "(no id)", entries$id[bad])
      problems <<- c(problems, paste0(message, ": ", paste(ids, collapse = ", ")))
    }
  }

  url_columns <- grep("^source_[0-9]+_url$", names(entries), value = TRUE)

  flag(is.na(entries$id) | duplicated(entries$id), "Missing or repeated id")
  flag(is.na(entries$title), "No title")
  flag(is.na(entries$summary), "No summary")
  flag(is.na(entries$place_label), "No place label")
  flag(!entries$type %in% names(entry_types), "Unknown type")
  flag(!entries$precision %in% precision_levels$precision, "Unknown precision")
  flag(is.na(entries$lat) | is.na(entries$lon), "Missing coordinates")
  flag(
    !is.na(entries$lat) & !is.na(entries$lon) &
      (entries$lat < uk_box$lat[1] | entries$lat > uk_box$lat[2] |
         entries$lon < uk_box$lon[1] | entries$lon > uk_box$lon[2]),
    "Coordinates outside the UK"
  )
  flag(
    !is.na(entries$year_start) & !is.na(entries$year_end) &
      entries$year_end < entries$year_start,
    "End year before start year"
  )
  flag(is.na(entries$source_1_label) | is.na(entries$source_1_url), "No source")
  for (column in url_columns) {
    url <- entries[[column]]
    flag(!is.na(url) & !grepl("^https://", url), paste("Link is not https in", column))
  }

  if (length(problems) > 0) {
    stop(
      "The spreadsheet needs fixing before the map can be built:\n- ",
      paste(problems, collapse = "\n- "),
      call. = FALSE
    )
  }
  entries
}

# ---- 3. Publish -------------------------------------------------------------

# Rounds coordinates to the number of decimal places the precision level allows.
# This runs before anything reaches the page, so the published file never holds
# a finer location than the contributor agreed to.
coarsen <- function(value, precision) {
  digits <- precision_levels$digits[match(precision, precision_levels$precision)]
  round(value, digits)
}

# "1988 to 1999", "From 1995", "2021", or the note if the row has one.
date_text <- function(year_start, year_end, date_note) {
  case_when(
    !is.na(date_note)                         ~ date_note,
    is.na(year_start)                         ~ "Date not recorded",
    is.na(year_end)                           ~ paste("From", year_start),
    year_end == year_start                    ~ as.character(year_start),
    TRUE                                      ~ paste(year_start, "to", year_end)
  )
}

# "1980s", "1990s" and so on, used by the When filter and the list headings.
period_of <- function(year_start) {
  ifelse(is.na(year_start), undated_label, paste0(floor(year_start / 10) * 10, "s"))
}

# The source links for one row, as a list of <a> tags.
source_links <- function(row) {
  numbers <- sub("^source_([0-9]+)_url$", "\\1", grep("^source_[0-9]+_url$", names(row), value = TRUE))
  links <- lapply(numbers, function(n) {
    label <- row[[paste0("source_", n, "_label")]]
    url <- row[[paste0("source_", n, "_url")]]
    if (is.na(label) || is.na(url)) return(NULL)
    tags$a(href = url, target = "_blank", rel = "noopener", label)
  })
  Filter(Negate(is.null), links)
}

# The words shown for one entry. The map popup and the list both use this, so
# the two can never disagree.
entry_body <- function(row, heading = tags$h3) {
  links <- source_links(row)
  tagList(
    heading(class = "entry-title", row$title),
    tags$p(
      class = "entry-meta",
      tags$span(class = "entry-type", `data-type` = row$type, row$type),
      tags$span(class = "entry-date", row$date_text),
      tags$span(class = "entry-place", row$place_label)
    ),
    tags$p(class = "entry-summary", row$summary),
    tags$p(class = "entry-shown", paste0("Location shown: ", tolower(row$shown_as), ".")),
    tags$p(
      class = "entry-sources",
      if (length(links) == 1) "Source: " else "Sources: ",
      HTML(paste(vapply(links, as.character, character(1)), collapse = ", "))
    )
  )
}

# Adds everything the page needs and drops the raw coordinates.
publish_entries <- function(entries) {
  published <- entries |>
    left_join(precision_levels, by = "precision") |>
    mutate(
      type      = factor(type, levels = names(entry_types)),
      lat_shown = coarsen(lat, precision),
      lon_shown = coarsen(lon, precision),
      colour    = unname(entry_types[as.character(type)]),
      date_text = date_text(year_start, year_end, date_note),
      period    = period_of(year_start),
      type      = as.character(type)
    ) |>
    arrange(is.na(year_start), year_start, title)

  published$popup <- vapply(
    seq_len(nrow(published)),
    function(i) as.character(tags$div(class = "entry", entry_body(published[i, ], heading = tags$h3))),
    character(1)
  )

  published |> select(-lat, -lon, -digits)
}

# The open data file offered for download. Same rows, published coordinates only.
public_table <- function(published) {
  published |>
    select(
      id, title, type, place_label, year_start, year_end, date_note,
      lat = lat_shown, lon = lon_shown, precision, summary,
      matches("^source_[0-9]+_(label|url)$")
    ) |>
    # Written as text, so rounding leaves no stray digits such as 51.479730000000004.
    mutate(lat = as.character(lat), lon = as.character(lon))
}

# Periods in reading order, with the undated group last.
period_order <- function(periods) {
  dated <- sort(unique(periods[periods != undated_label]))
  c(dated, intersect(undated_label, periods))
}
