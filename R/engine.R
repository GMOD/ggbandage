engine <- local({
  ctx <- NULL
  function() {
    if (is.null(ctx)) {
      if (engine_forked(loaded$pid)) {
        stop(
          "V8 hangs starting in a forked worker, such as parallel::mclapply()'s: ",
          "lay out in a socket cluster, such as parallel::makeCluster()'s",
          call. = FALSE
        )
      }
      fresh <- V8::v8()
      fresh$source(system.file("js", "bandage.js", package = "ggbandage"))
      ctx <<- fresh
    }
    ctx
  }
})

loaded <- new.env(parent = emptyenv())

.onLoad <- function(libname, pkgname) {
  loaded$pid <- Sys.getpid()
}

read_text <- function(path) paste(read_lines(path), collapse = "\n")

# A format 7 walk file, or an older .walks.bed.gz, which gfa-tabix refuses
# by name, asking for a rebuild
is_walk_file <- function(x) grepl("\\.walks(\\.bed)?\\.gz$", bare_name(x))

# The graph, its name, and the region a core reads it under. The `source` is
# GFA text: a GFA as it is, or the part of a segment index under `region`. For
# a walk file it is the cut to make, which the engine reads as tables, since
# GFA text has no line for the cut's departures, and anchors the region to
# the sequence it resolves
graph_source <- function(gfa, region, haplotypes, context, links = "walked") {
  if (is_walk_file(gfa) || is_tabix_graph(gfa)) {
    if (is.null(region)) {
      stop("an index holds a whole genome's graph; give the `region` to draw")
    }
    source <- if (is_walk_file(gfa)) {
      list(walks = walk_request(gfa, region, haplotypes, context, links))
    } else {
      list(text = cut_tabix(engine(), gfa, region))
    }
    return(list(source = source, name = region, region = NULL))
  }
  list(
    source = list(text = read_text(gfa)), name = basename(bare_name(gfa)),
    region = if (!is.null(region)) core_region(region)
  )
}

# The core reads a region as 0-based and half-open
core_region <- function(region) {
  locus <- parse_region(region)
  sprintf("%s:%.0f-%.0f", locus$refName, locus$start, locus$end)
}

#' The GFA a figure is drawn from
#'
#' A GFA file as it is, or the part of a gfa-to-tabix index or walk file under
#' `region`, as GFA text. Write it out for another tool, such as ggtubemap's
#' `read_gfa()`.
#' @inheritParams bandage_layout
#' @return GFA text, one string
#' @export
bandage_gfa <- function(gfa, region = NULL, haplotypes = NULL, context = NULL,
                        links = c("walked", "between")) {
  links <- match.arg(links)
  source <- graph_source(gfa, region, haplotypes, context, links)$source
  if (is.null(source$walks)) {
    source$text
  } else {
    engine()$call("bandage.cutWalks", source$walks, await = TRUE)
  }
}

#' Each walk's steps, with the bp each covers
#'
#' The walks (W and P lines) of the GFA that [bandage_gfa()] returns, a row
#' per step in walk order. A walk that passes a node more than once has a row
#' per pass, numbered from 0 in walk order across all the lines that hold
#' pieces of it, as [bandage_layout()] numbers a lifted walk's threads, so a
#' step joins to its thread on `name` and `pass`. A step on a segment with no
#' length, or with no S line, covers 0 bp.
#' @inheritParams bandage_gfa
#' @return a data frame of `walk`, as `sample#haplotype#contig:start-end` for
#'   a W line or the path's name for a P line; `step`, from 1 in each line;
#'   `node`; `pass`; and `start` and `end`, bp from the line's first base
#' @export
bandage_walk_steps <- function(gfa, region = NULL, haplotypes = NULL, context = NULL) {
  lines <- strsplit(bandage_gfa(gfa, region, haplotypes, context), "\n", fixed = TRUE)[[1]]
  records <- function(tag) strsplit(lines[startsWith(lines, tag)], "\t", fixed = TRUE)
  segments <- records("S\t")
  bp <- stats::setNames(vapply(segments, segment_bp, 0), vapply(segments, `[`, "", 2))
  walks <- c(
    lapply(records("W\t"), function(f) {
      ranged <- grepl("^[0-9]+$", f[5]) && grepl("^[0-9]+$", f[6])
      list(
        name = paste0(f[2], "#", f[3], "#", f[4], if (ranged) paste0(":", f[5], "-", f[6])),
        nodes = regmatches(f[7], gregexpr("[^<>]+", f[7]))[[1]]
      )
    }),
    lapply(records("P\t"), function(f) {
      list(name = f[2], nodes = sub("[+-]$", "", strsplit(f[3], ",", fixed = TRUE)[[1]]))
    })
  )
  empty <- data.frame(walk = character(), step = integer(), node = character(), start = numeric(), end = numeric())
  steps <- do.call(rbind, c(list(empty), lapply(Filter(function(w) length(w$nodes) > 0, walks), function(w) {
    length <- unname(bp[w$nodes])
    length[is.na(length)] <- 0
    data.frame(
      walk = w$name, step = seq_along(w$nodes), node = w$nodes,
      start = cumsum(length) - length, end = cumsum(length)
    )
  })))
  steps$pass <- stats::ave(seq_len(nrow(steps)), walk_base(steps$walk), steps$node, FUN = seq_along) - 1L
  steps[c("walk", "step", "node", "pass", "start", "end")]
}

segment_bp <- function(fields) {
  tag <- grep("^LN:i:", fields[-(1:3)], value = TRUE)
  if (length(tag)) as.numeric(substring(tag[1], 6)) else if (fields[3] == "*") 0 else nchar(fields[3])
}

# A piece of a walk names its range on the contig as `:start-end`, or as
# `[start-end]` the way vg writes it
walk_range <- "(:([0-9]+)-[0-9]+|\\[([0-9]+)-[0-9]+\\])$"

walk_base <- function(walk) sub(walk_range, "", walk)

walk_origin <- function(walk) {
  found <- regmatches(walk, regexec(walk_range, walk))
  vapply(found, function(m) if (length(m)) as.numeric(paste0(m[3], m[4])) else 0, 0)
}

#' Lay out a GFA graph with the Bandage engine
#'
#' @param gfa path or URL of a GFA file, plain or gzipped; of a gfa-to-tabix
#'   index (the `.graph.json` manifest, a format 2 `.graph.bed.gz` file, a
#'   format 1 `.segs.bed.gz` file, or a local prefix of either); or of a
#'   gfa-to-tabix `--walks` file (`.walks.gz`, with its `.walks.gz.idx`
#'   directory beside it). An index or walk file needs `region`
#' @param layout `"force"`, `"auto"`, `"ordered"` or `"samplerows"`
#' @param walks walks (P/W lines) to lift out of the drawing, each named in
#'   full or by a prefix such as `"HG00097#1"` or `"HG00097"`, which lifts
#'   every walk it begins. Walks lifted together share one panel, one flat
#'   colour each, side by side where they share nodes. Once one of them
#'   passes a node twice, each draws a thread per pass. A walk given as a
#'   list takes its colour too, as
#'   `list(walk = "HG01106#1", color = list(field = "pass"))`: `field` is
#'   `"walk"` for one flat colour, `"progress"` to shade it start to end, or
#'   `"pass"` to colour each trip it makes round nodes it steps again, with
#'   `scheme` naming the colour family. Under `"pass"`, `passNames` names the
#'   passes in place of `pass 1`, `pass 2`, and `passes`, a data frame of
#'   `start` and `end` in bp from the walk's first base, states them for a
#'   graph where the walk steps no node twice. [bandage_pass_bar()] draws the
#'   passes along the walk
#' @param facet `"walk"` for a panel per walk
#' @param width,height the size in px, 1/96 in, of the pane the drawing is fit
#'   to and its labels placed in, as a browser's canvas. The layout's `pane`
#'   is that pane in the drawing's units, `x` and `y` limits, which
#'   [autoplot()][autoplot.bandage_layout] draws as the panel. Give the size
#'   the panel is drawn at: a node's length and a gene's name are written in
#'   10 and 11 px text, which only at that size stand where bandage-core left
#'   room for them, and `width` decides whether strand arrows show. Under
#'   `engine = "stress"` the layout keeps what lies beside the reference clear
#'   of it at `width` by `height`, and a compressing `bubbleSpread` sizes its
#'   shortest nodes for `width`. The default engine under the default spread
#'   lays out the same at any size
#' @param region a 1-based locus, as a genome browser writes it, such as
#'   `"GRCh38#0#chr6:31,000,001-31,100,000"`, `"chr6:31000001..31100000"` or
#'   one base, `"chr6:31,000,001"`. On an index or walk file, the
#'   part of the graph under it, fetched by range request; on a GFA, the region
#'   the core crops to
#' @param genes path or URL of a GFF3 or BED file of genes on the reference,
#'   plain, gzipped, or bgzipped with a `.tbi` or `.csi` index beside it, to
#'   pin on the backbone. [geom_bandage_genes()] draws them
#' @param gene_names the name `genes` gives each backbone contig it names
#'   otherwise, such as `c(chr6 = "NC_000006.12")`. A name differing only by a
#'   `chr` prefix needs none
#' @param haplotypes on a walk file, the `sample#haplotype` walks to cut, every
#'   one when `NULL`
#' @param context on a walk file, bp of reference kept past each end of
#'   `region`; `NULL` keeps what the browser readers keep, gfa-tabix's
#'   `WALK_CONTEXT`
#' @param links on a walk file, the links drawn: `"walked"`, the default, for
#'   those walked by the haplotypes shown, which are the reference and the
#'   `haplotypes` asked for; or `"between"` for those taken by any haplotype
#'   between the nodes shown, which adds, say, a deletion or a turn round a
#'   repeat that only a haplotype left out of `haplotypes` has. The nodes are
#'   the same either way. A GFA file or an index takes no notice of it
#' @param frequencies each node's passes per haplotype, as a data frame of
#'   `name` and `frequency` such as [vcf_frequencies()] returns, or a numeric
#'   vector named by node. They override any `AF` tag and what the walks give,
#'   and `nodeWidth = "frequency"` draws them
#' @param small_sites `"hidden"`, the default, leaves out each site too small
#'   to draw at `width` by `height`: nodes off the reference, or a link
#'   skipping reference sequence, whose bp, its own and the reference's
#'   between where it attaches, come under 3 px at the drawn reference's px
#'   per bp. Everything at or over the bp the key's last line names is drawn;
#'   that line
#'   counts what it leaves out, and the layout's `sites` table lists each site:
#'   where it attaches (`refName`, `start`, `end`, and `x`, `y` in the
#'   drawing), its `bp`, the `nodes` and `links` it folds, and how many of the
#'   shown haplotypes step it, `count` of `total`. `"nodes"` draws every node
#'   at any size. Either way, in a graph with walks, a skip whose span on
#'   screen is too short to arch is drawn as its plain link, and the key's
#'   last line counts it
#' @param line_ends `"tip"`, the default, ends each line whose sequence leads
#'   on outside the loaded region in a small open arrow tip in its own colour,
#'   keyed "leads to sequence outside the loaded region". A tip is drawn only
#'   where the loaded data shows the sequence goes on, a haplotype that leaves
#'   or rejoins the reference outside the region or the reference itself, and
#'   the layout's `tips` table lists each one. `"stop"` draws none
#' @param ... other figure spec fields, such as `referencePath`,
#'   `colorScheme`, `contigThickness`, `quality`, `engine`
#'   (`"fmmm"`, the default, or `"stress"`), and `bubbleSpread` (`"auto"`, the
#'   default, which draws node length proportional to bp; `"open"` or `"wide"`,
#'   which lift short alleles; or `"compress"`, which pulls long and short
#'   nodes towards the mean), `nodeWidth`: `"walks"`, the default, as thick
#'   as the passes the walks make through a node, the most passes
#'   `contigThickness` thick, or by depth in a graph without walks;
#'   `"depth"`, wider the more walks pass a node against the mean;
#'   `"frequency"`, as wide as the share of haplotypes that pass it, full
#'   width at 1; or `"uniform"`, and `edgeWidth`: `"walks"`, the default, a
#'   link as thick as its passes on the nodes' scale, or `"uniform"`. Thickness
#'   by walks or depth is not drawn while the cut leaves stretches of a walk
#'   unloaded, and the key says so
#' @export
bandage_layout <- function(gfa, layout = "force", walks = NULL, facet = NULL,
                           width = 1000, height = 800, region = NULL,
                           genes = NULL, gene_names = NULL, haplotypes = NULL,
                           context = NULL, frequencies = NULL,
                           small_sites = c("hidden", "nodes"),
                           links = c("walked", "between"),
                           line_ends = c("tip", "stop"), ...) {
  small_sites <- match.arg(small_sites)
  line_ends <- match.arg(line_ends)
  links <- match.arg(links)
  src <- graph_source(gfa, region, haplotypes, context, links)
  spec <- c(
    list(
      layout = layout, width = width, height = height, smallSites = small_sites,
      lineEnds = line_ends
    ),
    if (!is.null(src$region)) list(region = src$region),
    if (length(walks)) list(walks = walk_layers(walks)),
    if (!is.null(facet)) list(facet = facet),
    if (!is.null(frequencies)) list(frequencies = frequency_map(frequencies)),
    list(...)
  )
  json <- engine()$call(
    "(source, name, spec, genes) => bandage.figure(source, name, spec, genes).then(JSON.stringify)",
    src$source, src$name, spec, gene_source(genes, gene_names),
    await = TRUE
  )
  d <- jsonlite::fromJSON(json)
  warn_unmatched(d)
  if (!is.null(d$unbound)) {
    warning(unbound_genes(genes, d$unbound), call. = FALSE)
  }
  as_bandage_layout(d)
}

# Each lifted walk as the engine reads it: a name, or a list whose pass names
# and stated passes stay arrays however few there are
walk_layers <- function(walks) {
  lapply(as.list(walks), function(layer) {
    if (is.list(layer)) {
      if (!is.null(layer$passNames)) {
        layer$passNames <- as.list(layer$passNames)
      }
      if (is.data.frame(layer$passes)) {
        layer$passes <- lapply(
          seq_len(nrow(layer$passes)),
          function(i) list(start = layer$passes$start[i], end = layer$passes$end[i])
        )
      }
    }
    layer
  })
}

warn_unmatched <- function(d) {
  missing <- unlist(d$unmatched)
  if (length(missing)) {
    warning(
      sprintf(
        "no walk named %s; the graph has %s",
        paste(missing, collapse = ", "), listed(d$walkNames, 6)
      ),
      call. = FALSE
    )
  }
}

listed <- function(x, n) {
  paste0(paste(utils::head(x, n), collapse = ", "), if (length(x) > n) ", ...")
}

frequency_map <- function(x) {
  if (is.data.frame(x)) x <- stats::setNames(x$frequency, x$name)
  as.list(x)
}

gene_source <- function(genes, gene_names = NULL) {
  if (is.null(genes)) {
    return(NULL)
  }
  format <- if (grepl("\\.bed(\\.gz)?$", bare_name(genes), ignore.case = TRUE)) "bed" else "gff3"
  names <- if (length(gene_names)) list(refNames = as.list(gene_names))
  index <- index_of(genes)
  if (!is.null(index)) {
    return(c(list(file = genes, index = index, format = format), names))
  }
  c(list(text = read_text(genes), format = format), names)
}

unbound_genes <- function(genes, unbound) {
  has <- unbound$names
  sprintf(
    "no sequence in %s names %s%s. Give gene_names the file's name for each, as c(\"%s\" = \"%s\")",
    genes,
    paste(unbound$contigs, collapse = ", "),
    if (length(has)) paste("; it has", listed(has, 4)) else "",
    unbound$contigs[1],
    if (length(has)) has[1] else "NC_000006.12"
  )
}

# The engine reads the file's directory, `.idx` after its name, by the same
# location
walk_request <- function(file, region, haplotypes, context, links) {
  c(
    list(file = file, links = links),
    if (!is.null(context)) list(context = context),
    if (length(haplotypes)) list(haplotypes = as.list(haplotypes)),
    parse_region(region)
  )
}

cut_tabix <- function(ctx, index, region) {
  ctx$call(
    "bandage.cutTabix",
    c(tabix_files(index), parse_region(region)),
    await = TRUE
  )
}

# A table the engine sends as columns, keeping the columns of an empty one
frame <- function(x) {
  cols <- lapply(x, function(col) if (length(col)) unlist(col) else numeric())
  as.data.frame(cols, stringsAsFactors = FALSE)
}

# The columns of the sites table, which the core leaves out with small sites
# drawn
no_sites <- sapply(
  c("site", "refName", "start", "end", "bp", "x", "y", "count", "total", "nodes", "links", "laneNodes", "laneLinks"),
  function(column) NULL
)

# The columns of the tips table, for a core that states none
no_tips <- sapply(
  c("panel", "node", "x", "y", "angle", "back", "side", "width", "color", "alpha", "faded"),
  function(column) NULL
)

# y down, as on screen, becomes y up, and the panels become a factor in the
# order the core placed them
as_bandage_layout <- function(d) {
  panels <- frame(d$panels)
  upright <- function(x, flip = "y") {
    for (col in flip) x[[col]] <- -x[[col]]
    if (!is.null(x$panel)) x$panel <- factor(x$panel, levels = panels$panel)
    x
  }

  info <- frame(d$nodeInfo)
  nodes <- upright(frame(d$nodes), c("y", "ny"))
  extra <- setdiff(names(info), "node")
  nodes[extra] <- info[match(nodes$node, info$node), extra]

  edges <- upright(frame(d$edges), c("y0", "cy0", "cy1", "y1", "ny", "ny1"))
  arrows <- upright(frame(d$arrows), c("y", "angle"))
  tips <- upright(frame(if (is.null(d$tips)) no_tips else d$tips), c("y", "angle"))
  rows <- upright(frame(d$rowLabels))
  keys <- frame(d$keys)
  genes <- upright(frame(d$pins))
  exons <- upright(frame(d$exons))
  labels <- upright(frame(d$labels), c("y", "y1", "y2"))
  sites <- upright(frame(if (is.null(d$sites)) no_sites else d$sites))
  passes <- frame(d$passes)
  pass_runs <- frame(d$passRuns)
  pass_bars <- frame(d$passBars)
  graph_key <- frame(d$meta$graphKey)
  pane <- list(x = c(d$pane$minX, d$pane$maxX), y = -c(d$pane$maxY, d$pane$minY))

  structure(
    list(
      nodes = nodes, edges = edges, arrows = arrows, tips = tips, rows = rows,
      panels = panels, keys = keys, genes = genes, exons = exons,
      labels = labels, passes = passes, pass_runs = pass_runs, pass_bars = pass_bars,
      sites = sites, graph_key = graph_key, pane = pane, meta = d$meta
    ),
    class = "bandage_layout"
  )
}

#' @export
print.bandage_layout <- function(x, ...) {
  cat(sprintf(
    "<bandage_layout> %d nodes and %d links drawn, %d panel(s), %s\n",
    length(unique(x$nodes$node)), length(unique(x$edges$edge)),
    nrow(x$panels), x$meta$generator
  ))
  folded <- x$meta$notDrawn
  if (length(folded)) {
    cat(folded, if (any(nzchar(x$sites$nodes))) '; small_sites = "nodes" draws the nodes', "\n", sep = "")
  }
  invisible(x)
}
