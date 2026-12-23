#' Each walk as a bar on its own bp
#'
#' The reference walk on the top row and every other walk below it, each a bar
#' of the sequence it carries between the reference nodes flanking the region.
#' A repeat expansion reads as bar length, which no node layout shows. On a
#' walk file, a haplotype with no step on the reference across the window
#' draws as a stepless row under the reference's bar, its readout stating the
#' stretch of reference between its departure's ends and its own bp there,
#' and no line beside its bar.
#' @inheritParams bandage_layout
#' @param haplotypes the walks to draw under the reference, by sample or
#'   `sample#haplotype`, every one when `NULL`: the spec's `rows.kept`. On a
#'   walk file, also the walks to cut, its `data.haplotypes`
#' @param reference the reference walk, when it is not the one rank-0
#'   segments name or the first: the spec's `data.reference`. A walk file and
#'   an rGFA are stored along one reference, so naming another, or a walk the
#'   graph lacks, warns and draws the rows against the graph's own
#' @param sort `"length"` puts the longest first; `"shared"`, the spec's
#'   `rows.sort`, puts each row under the one it shares the most graph nodes
#'   with, a layout aid that says nothing about relatedness
#' @param join bp of unshared sequence a ribbon runs across; `NULL` for 1/2000
#'   of the longest bar
#' @param genes a gene file of the reference, as [bandage_layout()] takes
#'   it. [autoplot()] boxes each gene on the reference's row and names it.
#'   The file has the reference's genes alone, so no other row gets a box
#' @return a `bandage_walk_rows`: `rows`, a row per walk with its `label`,
#'   `bp`, `line`, the one line [autoplot()] writes beside its bar: the bp the
#'   bar shows, after a greater-or-equal sign where its contig runs on, its
#'   change against the reference
#'   where it crosses the whole window, and `// N kb` for the bp its breaks
#'   stand for; `readout`, everything bandage-core says of the row, which a
#'   browser gives on hover; `linked`, `FALSE` for a walk measured from one flank, which gets
#'   no ribbons or letters, `stepless`, `TRUE` for a haplotype with no step on
#'   the reference across the window, whose `offReferenceBp` is its own bp
#'   between its departure's ends, and `placementChoice`, `TRUE` where an end
#'   of one of its departures lies on a node the reference passes more than
#'   once, so which pass it takes was the walk file writer's choice; `runs`, a
#'   row per stretch of a bar, `xmin` and `xmax` in bp along the row,
#'   with `kind` and, on the reference's path, `referenceStart` and
#'   `reversed`, `TRUE` where its steps run against the reference's strand,
#'   and on a gap, the `cause` a walk-file cut states:
#'   `missing`, `away`, `own`, `mixed`, `unread` or `departure`, else
#'   `outside`, and `heldBp`, the bp a stretch away from the window holds
#'   where it is drawn shorter; `causes`, the words bandage-core gives each
#'   cause, which a gap's `kind` takes. Each row reads its walk's contig as
#'   it is stored. A stretch of a haplotype the cut did not read in full,
#'   which has its length alone, has the `kind` `abridged`, a level that stays
#'   whatever words the key gives it: [autoplot()] labels it with the object's
#'   `abridged$label`, `length only: sequence not read`, over
#'   `abridged$count`, such as `3 of 90 haplotypes`, and writes
#'   `abridged$marks`' `text`, such as `106 kb · length only`, inside each
#'   mark with room for it, shrunk to fit down to 5.5 pt, or its `short`,
#'   `106 kb`, where only that fits.
#'   Its row, which ribbons and blocks leave out, ends its line and readout
#'   `not compared`, and `unabridged` reads such a haplotype in full;
#'   and `links`, a row per ribbon from row
#'   `row` to the next, `a0`/`a1` along the upper bar and `b0`/`b1` along the
#'   lower, `b0 > b1` where the lower walks it backwards; and `blocks`, a row
#'   per stretch of a block of nodes off the reference's path that two or more
#'   rows walk, `letter` A for the block with the most bp over every visit.
#'   A block counts once a stretch of it reaches 1.2% of the longest bar,
#'   wide enough to draw and letter. Which rows are drawn decides the blocks:
#'   another row can split one. With `genes`, also `genes`, a row per gene
#'   on the reference's row, `xmin` and `xmax` in bp along the row and
#'   `label`, its name, `NA` for one [autoplot()] boxes without a name, as
#'   an accession beside a gene symbol.
#' @export
bandage_walk_rows <- function(gfa, region = NULL, haplotypes = NULL,
                              unabridged = "auto", context = NULL,
                              reference = NULL,
                              sort = c("length", "shared"), join = NULL,
                              genes = NULL) {
  sort <- match.arg(sort)
  unabridged <- unabridged_option(unabridged)
  src <- graph_source(gfa, region, haplotypes, unabridged, context)
  rows <- Filter(Negate(is.null), list(
    kept = if (length(haplotypes)) as.list(haplotypes),
    sort = if (sort == "shared") sort
  ))
  spec <- Filter(length, list(
    data = Filter(Negate(is.null), list(
      region = if (!is.null(region)) core_region(region),
      reference = reference
    )),
    rows = rows,
    genes = genes_spec(genes)
  ))
  if (!length(spec)) spec <- stats::setNames(list(), character())
  d <- engine()$call(
    "(source, name, spec, join, genes) => bandage.walkRows(source, name, spec, join, genes).then(JSON.stringify)",
    src$source, src$name, spec, join, gene_source(spec$genes$data),
    await = TRUE
  )
  d <- jsonlite::fromJSON(d)
  say_length_only(d$message)
  warn_unmatched(d)
  if (length(d$overlaps)) warning(d$overlaps, call. = FALSE)
  if (length(d$referenceMissed)) {
    warning(sprintf(
      "reference = \"%s\" %s: the rows are drawn against %s",
      reference, d$referenceMissed, d$reference
    ), call. = FALSE)
  }
  if (length(d$unbound)) {
    warning(unbound_genes(spec$genes$data$url, d$unbound), call. = FALSE)
  }
  rows <- frame(d$rows)
  runs <- frame(d$runs)
  causes <- unlist(d$causes)
  runs$xmin <- runs$start
  runs$xmax <- runs$start + runs$bp
  kind <- ifelse(
    runs$unloaded, ABRIDGED,
    ifelse(runs$onReference, ON_PATH, OFF_PATH)
  )
  runs$kind <- factor(
    ifelse(runs$gap, causes[as.character(runs$cause)], kind),
    levels = unique(c(ON_PATH, OFF_PATH, causes, ABRIDGED))
  )
  runs$label <- rows$label[runs$row + 1]
  rows$xmax <- rows$end
  rows$end <- NULL
  compared <- ifelse(
    !rows$linked, paste0(PART, "no ribbons"),
    ifelse(rows$unloadedBp > 0, paste0(PART, d$abridgedKey$notCompared), "")
  )
  rows$readout <- paste0(rows$readout, compared)
  rows$line <- paste0(rows$line, compared)
  blocks <- frame(d$blocks)
  big <- sort(unique(blocks$block[blocks$bp >= max(rows$bp) * letter_share]))
  blocks <- blocks[blocks$block %in% big, ]
  blocks$block <- match(blocks$block, big) - 1
  blocks$xmin <- blocks$start
  blocks$xmax <- blocks$start + blocks$bp
  blocks$letter <- block_letters(blocks$block)
  hollow <- frame(d$hollowMarks)
  hollow$xmin <- hollow$start
  hollow$xmax <- hollow$start + hollow$bp
  boxed <- frame(d$genes)
  boxed$xmin <- boxed$start
  boxed$xmax <- boxed$start + boxed$bp
  structure(
    list(
      rows = rows, runs = runs, links = frame(d$links), blocks = blocks, breaks = frame(d$breaks),
      causes = causes, marks = d$marks, abridged = c(d$abridgedKey, list(marks = hollow)),
      genes = boxed, origin = d$origin, reference = d$reference
    ),
    class = "bandage_walk_rows"
  )
}

# Room past the longest bar for the lines beside the bars, as a share of it:
# 30%, or what the line reaching furthest takes at about 0.7% a character,
# which fits a figure 10 in wide, up to half. A line with less room than it
# needs is cut as it is drawn
readout_room <- function(rows, span) {
  reach <- (rows$xmax / span + 0.01 + nchar(rows$line) * 0.007) - 1
  min(0.5, max(0.3, reach))
}

PART <- " \u00b7 "
ELLIPSIS <- "\u2026"

# A line as it fits `room`, by `measure`: whole, or cut by whole parts from
# the end and closed with an ellipsis, down to its first part and the
# ellipsis, which stand whatever the room
fit_readout <- function(text, room, measure) {
  parts <- strsplit(text, PART, fixed = TRUE)[[1]]
  kept <- rev(seq_len(max(0, length(parts) - 1)))
  cuts <- vapply(kept, function(k) paste(c(parts[seq_len(k)], ELLIPSIS), collapse = PART), "")
  c(Filter(function(line) measure(line) <= room, c(text, cuts)), cuts[length(cuts)], text)[1]
}

GeomBandageReadout <- ggplot2::ggproto("GeomBandageReadout", ggplot2::Geom,
  required_aes = c("x", "y", "label"),
  default_aes = ggplot2::aes(colour = "grey25", size = 2.8),
  draw_key = ggplot2::draw_key_text,
  draw_panel = function(data, panel_params, coord, gap = 6) {
    if (nrow(data)) {
      grid::gTree(readouts = coord$transform(data, panel_params), gap = gap, cl = "bandage_readouts")
    } else {
      grid::nullGrob()
    }
  }
)

GeomBandageBoxText <- ggplot2::ggproto("GeomBandageBoxText", ggplot2::Geom,
  required_aes = c("xmin", "xmax", "ymin", "ymax", "label"),
  optional_aes = "short",
  default_aes = ggplot2::aes(colour = "grey20", size = 2.5),
  draw_key = ggplot2::draw_key_blank,
  draw_panel = function(data, panel_params, coord, pad = 3) {
    if (nrow(data)) {
      grid::gTree(boxes = coord$transform(data, panel_params), pad = pad, cl = "bandage_box_text")
    } else {
      grid::nullGrob()
    }
  }
)

GeomBandageGeneNames <- ggplot2::ggproto("GeomBandageGeneNames", ggplot2::Geom,
  required_aes = c("xmin", "xmax", "y", "label"),
  default_aes = ggplot2::aes(colour = GENE_INK, size = 2.6),
  draw_key = ggplot2::draw_key_blank,
  draw_panel = function(data, panel_params, coord) {
    if (nrow(data)) {
      grid::gTree(genes = coord$transform(data, panel_params), cl = "bandage_gene_names")
    } else {
      grid::nullGrob()
    }
  }
)

GENE_NAME_GAP <- 5
GENE_NAME_LANES <- 3

# The lane each name takes over the boxes, 0 the lowest, or NA where none of
# `lanes` has room: names `wide` px across centred on `x`, the first first. A
# name over lane 0 hangs on a line from its box, which no other name may
# cover. `taken` is a stretch of lane 0 no name may enter
gene_name_lanes <- function(x, wide, lanes, taken = NULL, gap = GENE_NAME_GAP) {
  left <- x - wide / 2 - gap / 2
  right <- x + wide / 2 + gap / 2
  lane <- rep(NA_integer_, length(x))
  for (i in seq_along(x)) {
    free <- vapply(seq_len(lanes) - 1L, function(k) {
      over <- function(j) left[j] < right[i] & right[j] > left[i]
      same <- which(lane == k)
      under <- which(lane < k)
      above <- which(lane > k)
      !any(over(same)) &&
        !any(left[under] < x[i] & right[under] > x[i]) &&
        !any(x[above] > left[i] & x[above] < right[i]) &&
        !(k == 0L && !is.null(taken) && left[i] < taken[2] && right[i] > taken[1])
    }, NA)
    if (any(free)) lane[i] <- which(free)[1] - 1L
  }
  lane
}

# Room over the reference's row for its genes' names, in rows: a line of them,
# and about half a row for each lane more they take at 0.8% of the longest bar
# a character, which is their width in a figure 10 in wide
gene_name_room <- function(genes, span) {
  named <- genes[!is.na(genes$label), ]
  lane <- gene_name_lanes(
    (named$xmin + named$xmax) / 2 / span, nchar(named$label) * 0.008, GENE_NAME_LANES,
    gap = 0.006
  )
  0.8 + 0.5 * max(0, ifelse(is.na(lane), GENE_NAME_LANES - 1, lane))
}

unnamed_genes <- function(n) paste(n, if (n == 1) "gene" else "genes", "not named")

# The smallest text written inside a box, in pt
BOX_TEXT_FLOOR <- 5.5

# The pt at which text `wide` px at `size` pt fits a box with `room` px across
# and `high` pt up: `size` where it fits whole, less where it has to shrink
box_text_size <- function(wide, room, high, size) {
  pmin(size, high, size * room / wide)
}

# What each box says and how large: its label at `size` pt, shrunk to fit
# down to the floor, else its short form the same way, else nothing
fit_box_text <- function(label, short, wide, short_wide, room, high, size, floor = BOX_TEXT_FLOOR) {
  whole <- box_text_size(wide, room, high, size)
  brief <- box_text_size(short_wide, room, high, size)
  text <- ifelse(whole >= floor, label, ifelse(brief >= floor, short, NA))
  data.frame(text = text, size = ifelse(whole >= floor, whole, brief))
}

#' @exportS3Method grid::makeContent
makeContent.bandage_box_text <- function(x) {
  d <- x$boxes
  size <- d$size[1] * ggplot2::.pt
  measure <- function(labels) {
    vapply(labels, function(text) {
      width_px(grid::grobWidth(grid::textGrob(text, gp = grid::gpar(fontsize = size))))
    }, 0)
  }
  short <- if (is.null(d$short)) d$label else d$short
  fit <- fit_box_text(
    d$label, short, measure(d$label), measure(short),
    room = (d$xmax - d$xmin) * width_px(grid::unit(1, "npc")) - 2 * x$pad,
    high = grid::convertHeight(grid::unit(d$ymax - d$ymin, "npc"), "points", valueOnly = TRUE),
    size = size
  )
  shown <- !is.na(fit$text)
  grid::setChildren(x, grid::gList(if (any(shown)) {
    grid::textGrob(
      fit$text[shown], grid::unit(((d$xmin + d$xmax) / 2)[shown], "npc"),
      grid::unit(((d$ymin + d$ymax) / 2)[shown], "npc"),
      gp = grid::gpar(col = d$colour[shown], fontsize = fit$size[shown])
    )
  }))
}

# Each gene's name over its box, the widest box named first. Names that would
# meet take higher lanes, and a note at the right counts those with no room
#' @exportS3Method grid::makeContent
makeContent.bandage_gene_names <- function(x) {
  panel <- width_px(grid::unit(1, "npc"))
  d <- x$genes[order(-round((x$genes$xmax - x$genes$xmin) * panel), x$genes$xmin), ]
  size <- d$size[1] * ggplot2::.pt
  name_font <- grid::gpar(col = d$colour[1], fontsize = size, fontface = "bold.italic")
  note_font <- grid::gpar(col = "grey40", fontsize = size)
  measure <- function(text, font) width_px(grid::grobWidth(grid::textGrob(text, gp = font)))
  high <- grid::convertHeight(grid::unit(1, "npc"), "inches", valueOnly = TRUE) * 96
  line <- size * 96 / 72 * 1.15
  lanes <- min(GENE_NAME_LANES, max(1, floor((1 - max(d$y)) * high / line)))
  at <- (d$xmin + d$xmax) / 2 * panel
  wide <- vapply(d$label, measure, 0, font = name_font)
  lane <- gene_name_lanes(at, wide, lanes)
  if (anyNA(lane)) {
    note <- measure(unnamed_genes(nrow(d)), note_font)
    lane <- gene_name_lanes(at, wide, lanes, taken = c(panel - note, Inf))
  }
  named <- !is.na(lane)
  raised <- named & lane > 0
  foot <- function(which, up) grid::unit(d$y[which], "npc") + px(up)
  grid::setChildren(x, grid::gList(
    if (any(raised)) {
      grid::segmentsGrob(
        px(at[raised]), foot(raised, 0), px(at[raised]), foot(raised, lane[raised] * line + 2),
        gp = grid::gpar(col = "grey55", lwd = 0.5)
      )
    },
    if (any(named)) {
      grid::textGrob(
        d$label[named], px(at[named]), foot(named, lane[named] * line + 3),
        vjust = 0, gp = name_font
      )
    },
    if (any(!named)) {
      grid::textGrob(
        unnamed_genes(sum(!named)), grid::unit(1, "npc"), foot(which.max(d$y), 3),
        hjust = 1, vjust = 0, gp = note_font
      )
    }
  ))
}

#' @exportS3Method grid::makeContent
makeContent.bandage_readouts <- function(x) {
  d <- x$readouts
  font <- grid::gpar(fontsize = d$size[1] * ggplot2::.pt, lineheight = 0.9)
  measure <- function(text) width_px(grid::grobWidth(grid::textGrob(text, gp = font)))
  wide <- width_px(grid::unit(1, "npc"))
  room <- wide * (1 - d$x) - x$gap
  lines <- vapply(seq_len(nrow(d)), function(i) fit_readout(d$label[i], room[i], measure), "")
  grid::setChildren(x, grid::gList(grid::textGrob(
    lines, grid::unit(d$x, "npc") + px(x$gap), grid::unit(d$y, "npc"),
    hjust = 0, gp = grid::gpar(col = d$colour, fontsize = font$fontsize, lineheight = font$lineheight)
  )))
}

# the share of the longest bar a block's stretch needs to be drawn and lettered
letter_share <- 0.012

block_letters <- function(i) {
  ifelse(i < 26, LETTERS[i %% 26 + 1], paste0(LETTERS[pmax(1, i %/% 26)], LETTERS[i %% 26 + 1]))
}

#' @export
print.bandage_walk_rows <- function(x, ...) {
  cat(sprintf(
    "<bandage_walk_rows> %d walks against %s, %s bp to %s bp\n",
    nrow(x$rows), x$reference,
    format(min(x$rows$bp), big.mark = ","), format(max(x$rows$bp), big.mark = ",")
  ))
  invisible(x)
}

#' Walk-row block letters, on the graph
#'
#' Letters each block that [autoplot()] letters on walk rows at the block's
#' node furthest from the middle of the drawing, so block A in the rows can be
#' found in the graph above them. Add it to the plot of a [bandage_layout()]
#' of the same graph. It finds a block's nodes on the first row that walks
#' the block.
#' @param rows a [bandage_walk_rows()] result
#' @param steps [bandage_walk_steps()] of the same graph, with the rows'
#'   haplotypes
#' @param size text size in mm
#' @export
geom_bandage_blocks <- function(rows, steps, size = 4) {
  nodes <- block_nodes(rows, steps)
  ggplot2::layer(
    geom = ggplot2::GeomLabel, stat = "identity", position = "identity",
    data = function(plot_data) block_spots(layout_of(plot_data), nodes),
    mapping = ggplot2::aes(x = x, y = y, label = letter),
    inherit.aes = FALSE, show.legend = FALSE,
    params = list(size = size, fontface = "bold", colour = "grey15", fill = "white")
  )
}

# The nodes off the reference's path under each block, read from every
# stretch of it on the first row that walks it. A row's bp count from
# contigStart on its contig, and a step's from the start its piece's name
# gives, or 0
block_nodes <- function(rows, steps) {
  base <- walk_base(steps$walk)
  reference <- steps$node[base == walk_base(rows$reference)]
  forward <- rows$rows[rows$rows$linked, c("row", "name", "contigStart")]
  breaks <- if (is.null(rows$breaks)) NO_BREAKS else rows$breaks
  blocks <- merge(rows$blocks, forward, by = "row")
  blocks <- blocks[blocks$row == stats::ave(blocks$row, blocks$letter, FUN = min), ]
  middle <- walk_origin(steps$walk) + (steps$start + steps$end) / 2
  found <- lapply(seq_len(nrow(blocks)), function(i) {
    b <- blocks[i, ]
    x <- drawn_along(middle - b$contigStart, breaks[breaks$row == b$row, ])
    under <- base == walk_base(b$name) & x >= b$xmin & x <= b$xmax & !(steps$node %in% reference)
    data.frame(letter = rep(b$letter, sum(under)), node = steps$node[under])
  })
  nodes <- do.call(rbind, c(list(data.frame(letter = character(), node = character())), found))
  nodes[!duplicated(nodes), ]
}

NO_BREAKS <- data.frame(row = integer(), at = numeric(), bp = numeric(), drawn = numeric())

# Where `along` bp of a row's contig past its bar's start are drawn, past
# its breaks: each `bp` of contig from `at` drawn `drawn` wide
drawn_along <- function(along, breaks) {
  shift <- numeric(length(along))
  inside <- rep(NA_real_, length(along))
  for (i in seq_len(nrow(breaks))) {
    b <- breaks[i, ]
    past <- is.na(inside) & along >= b$at + b$bp
    within <- is.na(inside) & !past & along > b$at
    inside[within] <- b$at - shift[within] + (along[within] - b$at) * b$drawn / b$bp
    shift[past] <- shift[past] + b$bp - b$drawn
  }
  ifelse(is.na(inside), along - shift, inside)
}

block_spots <- function(model, nodes) {
  all <- slid_back(model$nodes, model$meta, "x", "y")
  n <- merge(all, nodes, by.x = "name", by.y = "node")
  n <- n[order(-((n$x - stats::median(all$x))^2 + (n$y - stats::median(all$y))^2)), ]
  n[!duplicated(paste(n$panel, n$letter)), ]
}

#' @exportS3Method ggplot2::fortify
fortify.bandage_walk_rows <- function(model, data, ...) model$runs

# Each bar as tiles `tile` bp wide, about a px, each of the kind covering
# most of it, so a SNP's allele off the path draws no sliver. A tile on the
# path takes the reference position of its longest piece: a mean of pieces
# from far apart would name a position the walk never covers there.
bar_tiles <- function(runs, tile) {
  first <- floor(runs$xmin / tile)
  n <- pmax(1, ceiling(runs$xmax / tile) - first)
  i <- rep(seq_len(nrow(runs)), n)
  at <- first[i] + sequence(n) - 1
  from <- pmax(runs$xmin[i], at * tile)
  to <- pmin(runs$xmax[i], (at + 1) * tile)
  mid <- (from + to) / 2 - runs$xmin[i]
  position <- runs$referenceStart[i] + ifelse(runs$reversed[i], runs$bp[i] - mid, mid)
  bp <- to - from
  held <- bp > 0
  kind <- as.integer(runs$kind[i])[held]
  kinds <- nlevels(runs$kind)
  across <- max(at) + 1
  cell <- (runs$row[i] * across + at)[held]
  covered <- rowsum(bp[held], cell * kinds + kind - 1)
  share <- as.numeric(rownames(covered))
  most <- order(share %/% kinds, -covered[, 1])
  most <- most[!duplicated(share[most] %/% kinds)]
  on <- which(kind == match(ON_PATH, levels(runs$kind)))
  on <- on[order(cell[on], -bp[held][on])]
  on <- on[!duplicated(cell[on])]
  cells <- share[most] %/% kinds
  row <- cells %/% across
  ends <- tapply(runs$xmax, runs$row, max)
  data.frame(
    row = row,
    xmin = cells %% across * tile,
    xmax = pmin((cells %% across + 1) * tile, ends[as.character(row)]),
    kind = factor(levels(runs$kind)[share[most] %% kinds + 1], levels = levels(runs$kind)),
    position = position[held][on][match(cells, cell[on])],
    reversed = runs$reversed[i][held][on][match(cells, cell[on])]
  )
}

#' Walk rows as the Bandage view draws them
#'
#' A bar per walk on an axis of bp along the row, in bp, kb or Mb by the
#' longest bar, the walk's label on y
#' and its line past the bar's end. Sequence on the reference's path takes
#' the colour of the reference position it covers, so a duplicated stretch of
#' the reference shows the same colours wherever it recurs and an inverted
#' one shows them reversed. Charcoal is sequence on non-reference nodes,
#' keyed `off` the reference's `path`,
#' which may still resemble the reference, as an extra repeat copy does. A
#' letter marks a block of non-reference nodes that two or more drawn rows
#' walk, the same letter wherever the block recurs, and the three largest
#' blocks are filled and the rest grey, except under `hues = "walk"`, which
#' outlines every block. A hollow mark, pale grey under a solid grey rim, is
#' a stretch of a haplotype the cut did not read in full, which has its
#' length alone: it is drawn in the inks of the graph's hollow mark, with
#' its length and `length only` inside where it has room, in smaller text
#' down to 5.5 pt or as its length alone where that is what fits, and keyed
#' `length only: sequence not read` over the haplotypes that have one, such
#' as `3 of 90 haplotypes`. White chevrons
#' pointing left mark a stretch walked against the reference's strand. White
#' under a hairline
#' is sequence the bar does not draw: for a cut from a walk file, dashed where
#' the walk is away from the window, elsewhere on the reference or left out of
#' the graph, drawn no wider than a small fixed share of the reference's bar and crossed by a
#' slash where that shortens it, solid dark where a departure says the graph lacks it or the
#' haplotype has no step on the reference across the window, and dotted where
#' it is the walk's own sequence the cut did not read. The line past a bar
#' gives `// N kb` for the bp its slashes stand for; the rest, as where a walk
#' went on nodes filed elsewhere in the file and "placement choice" where a
#' departure's place was the walk file writer's choice, is in the rows'
#' `readout` column. Ribbons join the graph nodes
#' neighbouring rows share, violet where one row walks them backwards. Inside
#' a repeat, the ribbons show one pairing of the copies that keeps both rows in
#' order, and a missing ribbon does not mean the rows share nothing there.
#' @param object a `bandage_walk_rows`
#' @param ... unused
#' @param readouts write each row's `line` past its bar's end: its length and
#'   its difference from the reference. A line longer than the room beside its
#'   bar is cut by whole parts at the end and closed with an ellipsis
#' @param ribbons join the graph nodes neighbouring rows share
#' @param hues `"viridis"`; `"rainbow"` for the Bandage view's position
#'   hues, as [scale_fill_bandage_rainbow()] draws them, to set walk rows under
#'   a layout coloured by position; or `"walk"` for each row in the colours
#'   `layout` lifts its walk in, a flat colour or a progress ramp, to set rows
#'   under walks lifted together. A ramp takes each bp of the bar the colour the
#'   drawing gives that contig position, so it starts past the ramp's first
#'   colour where the cut reaches beyond the flank. A walk lifted with
#'   `color = list(field = "pass")` takes each pass's colour on the nodes it
#'   steps again, as its threads do. A grey
#'   strip above a row marks where its walk runs on the reference's path
#' @param layout the `bandage_layout` drawn above the rows. A row whose walk
#'   the layout lifts takes the name the layout's key gives it, and a swatch
#'   beside it where the walk is one flat colour; `hues = "walk"` takes the
#'   row's colours from there
#' @exportS3Method ggplot2::autoplot
autoplot.bandage_walk_rows <- function(object, ..., readouts = TRUE, ribbons = TRUE,
                                       hues = c("viridis", "rainbow", "walk"), layout = NULL) {
  hues <- match.arg(hues)
  walk_hued <- hues == "walk"
  rows <- object$rows
  span <- max(rows$xmax)
  unit <- axis_unit(span)
  all <- bar_tiles(object$runs, span / 600)
  inks <- row_inks(rows, layout, all$row, (all$xmin + all$xmax) / 2, object$breaks)
  if (walk_hued && all(is.na(inks$colour))) {
    stop(
      'hues = "walk" needs a `layout` that lifts the rows\' walks in flat colours or progress ramps',
      call. = FALSE
    )
  }
  swatches <- row_swatches(rows, if (!walk_hued) layout, inks$key)
  keyed <- !is.na(inks$key)
  rows$label[keyed] <- layout$keys$walk[inks$key[keyed]]
  reference <- rows$sample[1]
  half <- 0.2
  y <- nrow(rows) - rows$row
  bar_past <- function(pad, ...) {
    ggplot2::aes(xmin = xmin, xmax = xmax, ymin = y - half - pad, ymax = y + half + pad, ...)
  }
  bar <- function(...) bar_past(0, ...)
  all$y <- y[all$row + 1]
  all$ink <- inks$colour
  on <- all$kind == ON_PATH
  marks <- rows_key(
    reference, object$causes, object$abridged, walk_hued, object$marks$offReference, object$marks$onPathStrip
  )

  tiles <- all[on | (walk_hued & all$kind == OFF_PATH), ]
  tiles$fill <- ifelse(is.na(tiles$ink), "#9A9A9A", tiles$ink)
  plain <- tile_stretches(all[!on, ], which(!on))
  plain$key <- ifelse(plain$kind %in% names(marks$fill), plain$kind, marks$off)
  plain$fill <- ifelse(walk_hued & plain$key == marks$off, NA, marks$fill[plain$key])

  blocks <- object$blocks
  blocks$y <- y[blocks$row + 1]
  fills <- if (walk_hued) character() else c("#d4785f", "#d9a94e", "#c98aa3")
  filled <- blocks[blocks$block < length(fills), ]
  filled$letter <- factor(filled$letter, levels = block_letters(seq_along(fills) - 1))
  others <- blocks[blocks$block >= length(fills), ]
  others$key <- rep(marks$more, nrow(others))
  lettered <- blocks[blocks$bp >= span * letter_share, ]

  links <- if (ribbons) object$links else object$links[0, ]
  shown <- intersect(
    names(marks$fill),
    c(plain$key, ribbon_key(links), others$key, if (NROW(object$genes)) GENE_KEY)
  )
  strips <- all[walk_hued & on & all$row > 0 & marks$off %in% shown, c("row", "y", "xmin", "xmax")]
  rise <- if (nrow(strips)) STRIP_GAP + STRIP_HEIGHT else 0

  title <- paste(reference, "position, Mb")
  position_fill <- if (walk_hued) {
    NULL
  } else if (hues == "rainbow") {
    position_scale(scale_fill_bandage_rainbow, title)
  } else {
    position_scale(ggplot2::scale_fill_viridis_c, title)
  }
  outline <- if (length(shown)) {
    ggplot2::scale_colour_manual(
      NULL,
      values = marks$outline, breaks = shown, labels = unname(marks$text[shown]),
      guide = ggplot2::guide_legend(
        order = 2, nrow = if (length(shown) > 4) 2, byrow = TRUE, override.aes = list(
          fill = unname(marks$fill[shown]), linewidth = unname(marks$linewidth[shown]),
          linetype = unname(marks$dash[shown])
        )
      )
    )
  }
  ribbon_layer <- if (nrow(links)) {
    ggplot2::geom_polygon(
      data = ribbon_corners(links, y, half, rise),
      ggplot2::aes(x = x, y = y, group = id, colour = key, fill = I(marks$fill[key])),
      linewidth = 0.1
    )
  }
  swatch_layer <- if (nrow(swatches)) {
    ggplot2::geom_rect(
      data = data.frame(swatches, y = y[swatches$row + 1]),
      ggplot2::aes(
        xmin = -span * 0.035, xmax = -span * 0.012,
        ymin = y - half, ymax = y + half, fill = I(colour)
      )
    )
  }
  held <- object$runs[!is.na(object$runs$heldBp) & object$runs$heldBp > object$runs$bp, ]
  lean <- span * 0.004
  marks_at <- data.frame(x = (held$xmin + held$xmax) / 2, y = y[held$row + 1])
  break_halo <- ggplot2::geom_segment(
    data = marks_at,
    ggplot2::aes(x = x - lean, xend = x + lean, y = y - half - 0.05, yend = y + half + 0.05),
    colour = "white", linewidth = 2.2
  )
  break_line <- ggplot2::geom_segment(
    data = marks_at,
    ggplot2::aes(x = x - lean, xend = x + lean, y = y - half - 0.05, yend = y + half + 0.05),
    colour = "grey10", linewidth = 0.3
  )
  chevrons <- chevron_segments(all[on & all$reversed %in% TRUE, ], which(on & all$reversed %in% TRUE), span, half)
  chevrons$key <- rep(object$marks$reversed, nrow(chevrons))
  chevron_layer <- function(colour, linewidth, legend) {
    ggplot2::geom_segment(
      data = chevrons,
      ggplot2::aes(x = x, xend = xend, y = y, yend = yend, linetype = key),
      colour = colour, linewidth = linewidth, lineend = "round",
      show.legend = legend, key_glyph = draw_key_chevron
    )
  }
  chevron_layers <- if (nrow(chevrons)) {
    list(
      chevron_layer("#00000073", 0.9, FALSE),
      chevron_layer("white", 0.4, NA),
      ggplot2::scale_linetype_manual(
        NULL,
        values = stats::setNames("solid", object$marks$reversed),
        guide = ggplot2::guide_legend(order = 4)
      )
    )
  }
  break_layers <- if (nrow(held)) list(break_halo, break_line)
  readout_layer <- if (readouts) {
    ggplot2::layer(
      geom = GeomBandageReadout, stat = "identity", position = "identity",
      data = data.frame(x = rows$xmax, y = y, label = rows$line),
      mapping = ggplot2::aes(x = x, y = y, label = label),
      inherit.aes = FALSE, show.legend = FALSE
    )
  }
  hollow <- object$abridged$marks
  hollow_text <- if (NROW(hollow)) {
    ggplot2::layer(
      geom = GeomBandageBoxText, stat = "identity", position = "identity",
      data = data.frame(hollow, y = y[hollow$row + 1]),
      mapping = ggplot2::aes(xmin = xmin, xmax = xmax, ymin = y - half, ymax = y + half, label = text, short = short),
      inherit.aes = FALSE, show.legend = FALSE
    )
  }
  boxed <- object$genes
  gene_layers <- if (NROW(boxed)) {
    boxed$y <- y[boxed$row + 1]
    boxed$key <- rep(GENE_KEY, nrow(boxed))
    list(
      ggplot2::geom_rect(
        data = boxed, bar_past(GENE_PAD), fill = NA, colour = "white", linewidth = 0.9
      ),
      ggplot2::geom_rect(
        data = boxed, bar_past(GENE_PAD, colour = key), fill = NA, linewidth = 0.35,
        key_glyph = draw_key_gene
      ),
      ggplot2::layer(
        geom = GeomBandageGeneNames, stat = "identity", position = "identity",
        data = boxed[!is.na(boxed$label), ],
        mapping = ggplot2::aes(xmin = xmin, xmax = xmax, y = y + half + GENE_PAD, label = label),
        inherit.aes = FALSE, show.legend = FALSE
      )
    )
  }
  ggplot2::ggplot() +
    ribbon_layer +
    ggplot2::geom_rect(data = tiles, if (walk_hued) bar(fill = I(fill)) else bar(fill = position)) +
    ggplot2::geom_rect(
      data = strips,
      ggplot2::aes(xmin = xmin, xmax = xmax, ymin = y + half + STRIP_GAP, ymax = y + half + rise),
      fill = STRIP_FILL
    ) +
    ggplot2::geom_rect(
      data = plain,
      bar(colour = key, fill = I(fill), linetype = I(marks$dash[key]), linewidth = I(marks$linewidth[key]))
    ) +
    hollow_text +
    ggplot2::geom_rect(data = others, bar(colour = key), fill = marks$fill[[marks$more]], linewidth = 0.25) +
    ggplot2::geom_rect(data = filled, bar(alpha = letter, fill = I(fills[block + 1]))) +
    chevron_layers +
    break_layers +
    gene_layers +
    ggplot2::geom_text(
      data = lettered,
      ggplot2::aes(x = (xmin + xmax) / 2, y = y, label = letter, colour = I("grey10")),
      size = 2.6, fontface = "bold", show.legend = FALSE
    ) +
    ggplot2::scale_alpha_manual(
      paste("blocks off the", reference, "path that several rows walk:"),
      values = rep(1, length(fills)), drop = TRUE,
      guide = ggplot2::guide_legend(
        order = 3, override.aes = list(fill = fills[seq_along(levels(droplevels(filled$letter)))])
      )
    ) +
    position_fill +
    outline +
    ggplot2::scale_y_continuous(
      breaks = y, labels = rows$label,
      expand = ggplot2::expansion(add = c(0.4, if (NROW(boxed)) gene_name_room(boxed, span) else 0.4))
    ) +
    ggplot2::scale_x_continuous(
      paste(unit$name, if (nrow(held)) "along the row, breaks shortened" else "along the row"),
      labels = function(x) format(x / unit$bp, big.mark = ",", scientific = FALSE, trim = TRUE),
      expand = ggplot2::expansion(
        mult = c(if (nrow(swatches)) 0.045 else 0.01, if (readouts) readout_room(rows, span) else 0.02)
      )
    ) +
    ggplot2::labs(y = NULL) +
    ggplot2::coord_cartesian(clip = "off") +
    rows_theme() +
    swatch_layer +
    readout_layer
}

ON_PATH <- "on the reference's path"
ABRIDGED <- "abridged"
OFF_PATH <- "off the reference's path"
RIBBON <- "ribbon: next row walks the same nodes"
INVERTED <- "ribbon: next row walks them backwards"

# Neighbouring tiles of one row and kind as one stretch. `at` is each tile's
# place among all the bars' tiles, so a tile left out between two parts them
tile_stretches <- function(tiles, at) {
  parts <- diff(at) != 1 | diff(tiles$row) != 0 | diff(as.integer(tiles$kind)) != 0
  stretch <- cumsum(c(TRUE, parts))[seq_len(nrow(tiles))]
  data.frame(
    row = tapply(tiles$row, stretch, `[`, 1),
    y = tapply(tiles$y, stretch, `[`, 1),
    xmin = tapply(tiles$xmin, stretch, min),
    xmax = tapply(tiles$xmax, stretch, max),
    kind = tapply(as.character(tiles$kind), stretch, `[`, 1)
  )
}

# The rows' key in the order it is drawn, as each entry's `text`, `fill`,
# `outline`, `dash` and `linewidth` by its label, or for an abridged stretch by its kind. `off` names sequence off the reference's path, or
# under walk hues the grey strip over sequence on it, in core's words `off_text` and `strip_text` where given, and `more` the
# shared blocks past the filled ones
rows_key <- function(reference, causes, abridged, walk_hued, off_text = NULL, strip_text = NULL) {
  off <- paste(if (walk_hued) "grey above: on the" else "off the", reference, "path")
  more <- if (walk_hued) "outlined: a block several rows walk" else "more shared blocks"
  entry <- function(label, fill, outline, dash = "solid", text = label, linewidth = 0.25) {
    data.frame(label, fill, outline, dash, text, linewidth)
  }
  entries <- rbind(
    entry(
      off, if (walk_hued) STRIP_FILL else CHARCOAL, if (walk_hued) NA else CHARCOAL,
      text = if (is.null(given <- if (walk_hued) strip_text else off_text)) off else given
    ),
    entry(causes[["away"]], "white", "#9a9a9a", "22"),
    entry(causes[["outside"]], "white", "#bdbdbd", "22"),
    entry(causes[["missing"]], "white", "#6e6e6e"),
    entry(causes[["departure"]], "white", "#6e6e6e"),
    entry(causes[["own"]], "white", "#9a9a9a", "12"),
    entry(causes[["mixed"]], "white", "#6e6e6e", "12"),
    entry(causes[["unread"]], "white", "#6e6e6e", "22"),
    entry(
      ABRIDGED, abridged$fill, abridged$rim,
      text = paste(c(abridged$label, if (isTRUE(nzchar(abridged$count))) abridged$count), collapse = "\n"),
      linewidth = HOLLOW_RIM
    ),
    entry(RIBBON, "#cfe0f2", "#cfe0f2"),
    entry(INVERTED, "#b9abdb", "#b9abdb"),
    entry(more, if (walk_hued) NA else "#d4d4d4", "#7a7a7a"),
    entry(GENE_KEY, NA, GENE_INK, text = paste("gene on", reference), linewidth = 0.35)
  )
  by_label <- function(column) stats::setNames(entries[[column]], entries$label)
  list(
    off = off, more = more, text = by_label("text"),
    fill = by_label("fill"), outline = by_label("outline"), dash = by_label("dash"),
    linewidth = by_label("linewidth")
  )
}

HOLLOW_RIM <- 0.55
GENE_KEY <- "gene"
GENE_PAD <- 0.08

ribbon_key <- function(links) ifelse(links$b0 > links$b1, INVERTED, RIBBON)

# Each ribbon's four corners, from the foot of its upper bar to the top of the
# lower one, `rise` higher where the lower bar carries a strip
ribbon_corners <- function(links, y, half, rise) {
  top <- y[links$row + 1] - half
  bottom <- top - 1 + 2 * half + rise
  data.frame(
    id = rep(seq_len(nrow(links)), each = 4),
    x = c(rbind(links$a0, links$a1, links$b1, links$b0)),
    y = c(rbind(top, top, bottom, bottom)),
    key = rep(ribbon_key(links), each = 4)
  )
}

rows_theme <- function() {
  list(
    ggplot2::theme_minimal(base_size = 10),
    ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "white", colour = NA),
      panel.grid.major.y = ggplot2::element_blank(),
      panel.grid.minor = ggplot2::element_blank(),
      axis.title.x = ggplot2::element_text(size = 9, colour = "grey30"),
      legend.position = "top",
      legend.justification = "left",
      legend.box = "vertical",
      legend.box.just = "left",
      legend.spacing.y = grid::unit(2, "pt"),
      legend.title = ggplot2::element_text(size = 9, colour = "grey30"),
      legend.key.size = grid::unit(10, "pt")
    )
  )
}

# Chevrons pointing left along each stretch of tiles walked against the
# reference, segments of about a bar's height apart, the stretches split at
# any tile of other ink; `at` is each tile's place among all the bars' tiles
chevron_segments <- function(tiles, at, span, half) {
  none <- data.frame(x = numeric(), xend = numeric(), y = numeric(), yend = numeric())
  if (!nrow(tiles)) {
    return(none)
  }
  stretches <- tile_stretches(tiles, at)
  pitch <- span * 0.012
  depth <- span * 0.004
  rise <- half * 0.6
  room <- stretches$xmax - stretches$xmin - depth
  n <- ifelse(room < 0, 0, floor(room / pitch) + 1)
  i <- rep(seq_len(nrow(stretches)), n)
  x <- stretches$xmin[i] + (room[i] - (n[i] - 1) * pitch) / 2 + (sequence(n) - 1) * pitch
  y <- stretches$y[i]
  data.frame(
    x = c(x + depth, x), xend = c(x, x + depth),
    y = c(y + rise, y), yend = c(y, y - rise)
  )
}

# The key's chevron: a grey bar with a white chevron pointing left
draw_key_chevron <- function(data, params, size) {
  grid::grobTree(
    grid::rectGrob(gp = grid::gpar(fill = "#9e9e9e", col = NA)),
    grid::polylineGrob(c(0.65, 0.35, 0.65), c(0.8, 0.5, 0.2), gp = grid::gpar(col = "white", lwd = 1.6))
  )
}

# The key's gene: a box standing past a grey bar, as it does on the row, where
# a box alone is the mark of sequence the graph leaves out
draw_key_gene <- function(data, params, size) {
  grid::grobTree(
    grid::rectGrob(height = 0.5, gp = grid::gpar(fill = "#9e9e9e", col = NA)),
    grid::rectGrob(width = 0.6, gp = grid::gpar(fill = NA, col = GENE_INK, lwd = 1))
  )
}

# The unit an axis `span` bp long counts in
axis_unit <- function(span) {
  if (span < 2000) {
    list(name = "bp", bp = 1)
  } else if (span < 2e6) {
    list(name = "kb", bp = 1000)
  } else {
    list(name = "Mb", bp = 1e6)
  }
}

STRIP_FILL <- "#8c8c8c"
STRIP_GAP <- 0.03
STRIP_HEIGHT <- 0.06

# A swatch beside each row whose walk the layout lifts in one flat colour
row_swatches <- function(rows, layout, key = row_inks(rows, layout)$key) {
  keyed <- !is.na(key) & !is.null(layout$keys)
  colour <- rep("", nrow(rows))
  colour[keyed] <- layout$keys$color[key[keyed]]
  data.frame(row = rows$row, colour = colour)[nzchar(colour), ]
}

# Columns as JSON, a missing value as null, for bandage-core's tables
columns_json <- function(x) {
  V8::JS(jsonlite::toJSON(x, dataframe = "columns", na = "null", digits = NA))
}

# The layout's pass runs with the key row of their walk, from 0
pass_keys <- function(layout) {
  runs <- layout$pass_runs
  data.frame(
    key = match(runs$walk, layout$keys$walk) - 1,
    start = as.numeric(runs$start), end = as.numeric(runs$end), color = as.character(runs$color)
  )
}

# Which key names each row's walk, `key`, and the colour bandage-core's walk
# rows give `x` bp along bar `row`, `colour`: the lifted walk's flat colour,
# its progress ramp at the contig position `x` covers, or the colour of the
# pass it is on where it steps a node again, NA on a row no lifted walk inks
row_inks <- function(rows, layout, row = integer(), x = numeric(), breaks = NO_BREAKS) {
  inks <- if (is.null(layout$keys)) {
    list(key = NULL, color = NULL)
  } else {
    engine()$call(
      "bandage.walkRowInks",
      columns_json(layout$keys[intersect(c("name", "stops", "field", "contig", "start", "end", "ownLengths"), names(layout$keys))]),
      columns_json(rows[intersect(c("name", "bp", "contig", "contigStart"), names(rows))]),
      columns_json(data.frame(row = row, offset = x)),
      columns_json(pass_keys(layout)),
      columns_json(breaks)
    )
  }
  list(
    key = if (length(inks$key)) as.integer(inks$key) + 1L else rep(NA_integer_, nrow(rows)),
    colour = if (length(inks$color)) as.character(inks$color) else rep(NA_character_, length(row))
  )
}
