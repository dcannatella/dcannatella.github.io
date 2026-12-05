# ============================================================
# read_bib.R: reads _data/publications.bib and turns it into HTML.
# Base R only (no packages to install). Sourced by publications.qmd.
#
# Main functions:
#   read_bib(path)           -> list of entries (one per BibTeX record)
#   bib_entry_html(entry)    -> HTML block for one publication
#   bib_section_order / bib_section_for(type) -> which section an entry goes in
# ============================================================

# Owner's name, matched in author lists to make it bold.
bib_owner_pattern <- "Cannatella"

# ---- 1. Parse the BibTeX file --------------------------------
read_bib <- function(path) {
  txt <- paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  ch  <- strsplit(txt, "")[[1]]
  n   <- length(ch)
  i   <- 1
  out <- list()

  # Read characters from position i until one of `stops` (not included)
  read_until <- function(i, stops) {
    start <- i
    while (i <= n && !(ch[i] %in% stops)) i <- i + 1
    s <- if (i > start) paste(ch[start:(i - 1)], collapse = "") else ""
    list(s = s, i = i)
  }
  # Skip spaces, tabs, line breaks and commas
  skip_ws <- function(i) {
    while (i <= n && ch[i] %in% c(" ", "\t", "\n", "\r", ",")) i <- i + 1
    i
  }

  repeat {
    while (i <= n && ch[i] != "@") i <- i + 1   # find next entry
    if (i > n) break
    i <- i + 1
    r <- read_until(i, c("{", "("))              # entry type, e.g. article
    type <- tolower(trimws(r$s))
    i <- r$i + 1
    r <- read_until(i, c(","))                   # citation key
    key <- trimws(r$s)
    i <- r$i + 1

    fields <- list()
    repeat {                                     # the "name = value" pairs
      i <- skip_ws(i)
      if (i > n || ch[i] == "}") { i <- i + 1; break }
      r <- read_until(i, c("="))
      fname <- tolower(trimws(r$s))
      i <- skip_ws(r$i + 1)
      if (i > n) break
      if (ch[i] == "{") {                        # value in braces, may nest
        depth <- 0; start <- i + 1
        while (i <= n) {
          if (ch[i] == "{") depth <- depth + 1
          if (ch[i] == "}") { depth <- depth - 1; if (depth == 0) break }
          i <- i + 1
        }
        val <- paste(ch[start:(i - 1)], collapse = "")
        i <- i + 1
      } else if (ch[i] == "\"") {                # value in quotes
        start <- i + 1; i <- i + 1
        while (i <= n && ch[i] != "\"") i <- i + 1
        val <- paste(ch[start:(i - 1)], collapse = "")
        i <- i + 1
      } else {                                   # bare number, e.g. year = 2020
        r <- read_until(i, c(",", "}"))
        val <- trimws(r$s); i <- r$i
      }
      fields[[fname]] <- val
    }
    out[[length(out) + 1]] <- list(type = type, key = key, fields = fields)
  }
  out
}

# ---- 2. Small text helpers -----------------------------------
# Turn LaTeX bits into plain HTML text
bib_clean <- function(x) {
  if (is.null(x) || is.na(x)) return("")
  x <- gsub("\\\\&", "&amp;", x)        # \&  -> &amp;
  x <- gsub("\\{|\\}", "", x)           # remove braces used for capitals
  x <- gsub("--", "–", x)          # -- -> en dash (pages, ranges)
  x <- gsub("\\s+", " ", x)
  trimws(x)
}

# "A and B and C" -> "A, B & C", with the owner in bold
bib_authors_html <- function(x) {
  if (is.null(x) || x == "") return("")
  a <- trimws(strsplit(bib_clean(x), "\\s+and\\s+")[[1]])
  a <- ifelse(grepl(bib_owner_pattern, a),
              paste0("<strong>", a, "</strong>"), a)
  n <- length(a)
  if (n == 1) return(a)
  paste0(paste(a[-n], collapse = ", "), " &amp; ", a[n])
}

# Venue line: journal or book title, then volume / number / pages
bib_venue_html <- function(f) {
  if (!is.null(f$journal))       base <- bib_clean(f$journal)
  else if (!is.null(f$booktitle)) base <- paste0("In: ", bib_clean(f$booktitle))
  else if (!is.null(f$institution)) base <- bib_clean(f$institution)
  else if (!is.null(f$publisher)) base <- bib_clean(f$publisher)
  else base <- ""
  parts <- c(base,
             if (!is.null(f$volume)) paste0("Vol. ", bib_clean(f$volume)),
             if (!is.null(f$number)) paste0("No. ", bib_clean(f$number)),
             if (!is.null(f$pages))  paste0("pp. ", bib_clean(f$pages)),
             if (!is.null(f$note))   bib_clean(f$note))
  parts <- parts[nzchar(parts)]
  paste(parts, collapse = ", ")
}

# ---- 3. Sections: which BibTeX type goes where -----------------
bib_section_for <- function(type) {
  switch(type,
    article                     = "01|Journal Articles",
    incollection                = "02|Book Chapters",
    inbook                      = "02|Book Chapters",
    inproceedings               = "03|Conference Papers",
    conference                  = "03|Conference Papers",
    "04|Reports & Other Outputs"   # techreport, misc, and any other type
  )
}

# ---- 4. HTML for one entry (same classes as the old page) -----
bib_entry_html <- function(e) {
  f <- e$fields
  year  <- bib_clean(f$year)
  title <- bib_clean(f$title)
  doi   <- if (!is.null(f$doi)) {
    sprintf('<a class="dc-pub-link" href="https://doi.org/%s" target="_blank">DOI &rarr;</a>',
            bib_clean(f$doi))
  } else ""
  pdf   <- if (!is.null(f$url)) {
    sprintf('<a class="dc-pub-link" href="%s" target="_blank">&darr; PDF</a>', bib_clean(f$url))
  } else ""
  abst  <- if (!is.null(f$abstract)) {
    sprintf('<p class="dc-pub-abstract">%s</p>', bib_clean(f$abstract))
  } else ""
  tags  <- if (!is.null(f$keywords)) {
    kw <- trimws(strsplit(bib_clean(f$keywords), ",")[[1]])
    paste0('<div class="dc-tag-row" style="margin-top:0.6rem;">',
           paste0('<span class="dc-tag">', kw, '</span>', collapse = " "), '</div>')
  } else ""

  paste0(
    '\n<div class="dc-pub" id="', e$key, '">\n',
    '  <div class="dc-pub-year">', year, '</div>\n',
    '  <div>\n',
    '  <div class="dc-pub-title">', title, '</div>\n',
    '  <div class="dc-pub-authors">', bib_authors_html(f$author), '</div>\n',
    '  <div class="dc-pub-venue">', bib_venue_html(f), '</div>\n',
    '  ', abst, '\n',
    '  ', tags, '\n',
    '  <div class="dc-pub-links">', doi, pdf, '</div>\n',
    '  </div>\n',
    '</div>\n'
  )
}
