# A forked worker is refused a started engine too: V8's garbage collector waits
# for its background threads, which a fork does not copy, so the worker hangs at
# the first collection that needs them
engine <- local({
  ctx <- NULL
  function() {
    if (engine_forked(loaded$pid)) {
      stop(
        "V8 hangs in a forked worker, such as parallel::mclapply()'s: ",
        "lay out in a socket cluster, such as parallel::makeCluster()'s",
        call. = FALSE
      )
    }
    if (is.null(ctx)) {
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

# The graph and its name. The `source` is GFA text: a GFA as it is, read
# under the spec's region, or the part of a segment index under `region`,
# which is the region already, as the spec's format `tabix` says. For a walk file it is the cut to make, which
# the engine reads as tables, since GFA text has no line for the cut's
# departures, and anchors the region to the sequence it resolves
graph_source <- function(gfa, region, haplotypes, unabridged, context, links = "walked") {
  if (is_walk_file(gfa) || is_tabix_graph(gfa)) {
    if (is.null(region)) {
      stop("an index holds a whole genome's graph; give the `region` to draw")
    }
    source <- if (is_walk_file(gfa)) {
      list(walks = walk_request(gfa, region, haplotypes, unabridged, context, links))
    } else {
      list(text = cut_tabix(engine(), gfa, region))
    }
    return(list(source = source, name = region))
  }
  list(source = list(text = read_text(gfa)), name = basename(bare_name(gfa)))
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
#' @param links on a walk file, the links drawn: `"walked"`, the default, for
#'   those walked by the haplotypes shown, which are the reference and the
#'   `haplotypes` asked for; or `"between"` for those taken by any haplotype
#'   between the nodes shown, which adds, say, a deletion or a turn round a
#'   repeat that only a haplotype left out of `haplotypes` has. The nodes are
#'   the same either way. A GFA file or an index takes no notice of it. The
#'   spec's `data.links`, which [bandage_layout()] takes in its `data`
#' @return GFA text, one string
#' @export
bandage_gfa <- function(gfa, region = NULL, haplotypes = NULL, unabridged = "auto",
                        context = NULL, links = c("walked", "between")) {
  links <- match.arg(links)
  unabridged <- unabridged_option(unabridged)
  source <- graph_source(gfa, region, haplotypes, unabridged, context, links)$source
  if (is.null(source$walks)) {
    source$text
  } else {
    cut <- engine()$call("bandage.cutWalks", source$walks, await = TRUE)
    say_length_only(cut$message)
    cut$gfa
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
#'   `node`; `strand`, `"-"` where the step reads the node backwards; `pass`;
#'   and `start` and `end`, bp from the line's first base
#' @export
bandage_walk_steps <- function(gfa, region = NULL, haplotypes = NULL, unabridged = "auto",
                               context = NULL) {
  lines <- strsplit(bandage_gfa(gfa, region, haplotypes, unabridged, context), "\n", fixed = TRUE)[[1]]
  records <- function(tag) strsplit(lines[startsWith(lines, tag)], "\t", fixed = TRUE)
  segments <- records("S\t")
  bp <- stats::setNames(vapply(segments, segment_bp, 0), vapply(segments, `[`, "", 2))
  walks <- c(
    lapply(records("W\t"), function(f) {
      ranged <- grepl("^[0-9]+$", f[5]) && grepl("^[0-9]+$", f[6])
      list(
        name = paste0(f[2], "#", f[3], "#", f[4], if (ranged) paste0(":", f[5], "-", f[6])),
        nodes = regmatches(f[7], gregexpr("[^<>]+", f[7]))[[1]],
        strands = ifelse(regmatches(f[7], gregexpr("[<>]", f[7]))[[1]] == "<", "-", "+")
      )
    }),
    lapply(records("P\t"), function(f) {
      steps <- strsplit(f[3], ",", fixed = TRUE)[[1]]
      list(
        name = f[2], nodes = sub("[+-]$", "", steps),
        strands = ifelse(endsWith(steps, "-"), "-", "+")
      )
    })
  )
  empty <- data.frame(
    walk = character(), step = integer(), node = character(), strand = character(),
    start = numeric(), end = numeric()
  )
  steps <- do.call(rbind, c(list(empty), lapply(Filter(function(w) length(w$nodes) > 0, walks), function(w) {
    length <- unname(bp[w$nodes])
    length[is.na(length)] <- 0
    data.frame(
      walk = w$name, step = seq_along(w$nodes), node = w$nodes, strand = w$strands,
      start = cumsum(length) - length, end = cumsum(length)
    )
  })))
  steps$pass <- stats::ave(seq_len(nrow(steps)), walk_base(steps$walk), steps$node, FUN = seq_along) - 1L
  steps[c("walk", "step", "node", "strand", "pass", "start", "end")]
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
#' Builds a graph spec in bandage-core's grammar from the arguments, the spec
#' panbandage, JBrowse's graph plugin and `bandage-figure` read too, and lays
#' the graph out and draws it as tables. The R arguments build the spec's
#' `data`, `layout`, `walks`, `facet`, `genes`, `width` and `height`; `...`
#' takes any other part of it, spelled as the grammar spells it, so
#' `nodes = list(encoding = list(color = list(field = "depth")))` colours the
#' nodes by depth. Core refuses a key the grammar does not have, naming the
#' keys its part takes. A key the grammar has and the drawing is made without
#' is a warning that names the key and says why: another layout mode's, as
#' `layout = list(mode = "anchored", engine = "stress")`; one whose own part
#' is off, as `facet = "walk"` with one walk lifted; or a name that matches
#' nothing in the graph, as a walk no walk has. What the graph decides for a
#' key left unset is not said. The layout keeps the spec as stated, which
#' [bandage_spec()] writes back, and the spec as resolved on the graph, every
#' default filled and each domain measured, as `meta$spec`, which
#' [autoplot()][autoplot.bandage_layout] maps with `aes()` and scales.
#' @param gfa path or URL of a GFA file, plain or gzipped; of a gfa-to-tabix
#'   index (the `.graph.json` manifest, a format 2 `.graph.bed.gz` file, a
#'   format 1 `.segs.bed.gz` file, or a local prefix of either); or of a
#'   gfa-to-tabix `--walks` file (`.walks.gz`, with its `.walks.gz.idx`
#'   directory beside it). An index or walk file needs `region`. The spec's
#'   `data.url`
#' @param layout the spec's `layout`: a mode, `"force"`, `"anchored"`,
#'   `"ordered"` or `"samplerows"`, or the whole object, as
#'   `list(mode = "force", engine = "stress", spread = "compress")`
#' @param walks the spec's `walks`, the walks (P/W lines) to lift out of the
#'   drawing: names, each in full or a prefix such as `"HG00097#1"` or
#'   `"HG00097"`, which lifts every walk it begins, or a list of the
#'   grammar's walk entries, as
#'   `list(name = "HG01106#1", encoding = list(color = list(field = "pass")))`.
#'   Walks lifted together share one panel, one flat colour each, side by side
#'   where they share nodes; once one of them passes a node twice, each draws
#'   a thread per pass. A walk's `color` field is `"walk"` for one flat colour,
#'   `"progress"` to shade it start to end, or `"pass"` to colour each trip it
#'   makes round nodes it steps again, with `scale = list(scheme = )` naming
#'   the colour family. Its `passes`, a data frame, names the passes core
#'   finds by `pass`, counted from 0 as the lane rows' `pass` column counts
#'   them, with a `name` each, or states them by `start` and `end` in bp from
#'   the walk's first base, for a walk that steps no node twice.
#'   [bandage_pass_bar()] draws the passes along the walk
#' @param facet the spec's `facet`: `"walk"` for a panel per lifted walk, or
#'   `list(field = "walk", columns = 2)`
#' @param ncol panels across, the facet's `columns`
#' @param width,height the size in px, 1/96 in, of the pane the drawing is fit
#'   to and its labels placed in, as a browser's canvas. The layout's `pane`
#'   is that pane in the drawing's units, `x` and `y` limits, which
#'   [autoplot()][autoplot.bandage_layout] draws as the panel. Give the size
#'   the panel is drawn at: a node's length and a gene's name are written in
#'   10 and 11 px text, which only at that size stand where bandage-core left
#'   room for them. In a graph with no reference, `width` decides which links
#'   have room for an arrowhead. On a graph with a reference, the force layout
#'   shapes only what is large enough at that size and hangs each smaller
#'   variant on the reference, so a new size can change the drawing's shape. Under
#'   `layout = list(engine = "stress")` the layout keeps what lies beside the
#'   reference clear of it at `width` by `height`, and a compressing `spread`
#'   sizes its shortest nodes for `width`. With no `height`, the pane is as
#'   tall as the drawing needs at `width`, from 160 px to 800, as
#'   `bandage-figure` sizes it: a row layout's rows (`"anchored"`,
#'   `"samplerows"` or `"ordered"`), which core lays a fixed px apart, or
#'   another layout's own shape. A faceted layout's panes are 800 px tall
#' @param region a 1-based locus, as a genome browser writes it, such as
#'   `"GRCh38#0#chr6:31,000,001-31,100,000"`, `"chr6:31000001..31100000"` or
#'   one base, `"chr6:31,000,001"`. On an index or walk file, the
#'   part of the graph under it, fetched by range request; on a GFA, the region
#'   the core crops to. The spec's `data.region`, which core reads 0-based
#' @param genes the spec's `genes`: path or URL of a GFF3, GTF or BED file of genes
#'   on the reference, plain, gzipped, or bgzipped with a `.tbi` or `.csi`
#'   index beside it, to pin on the backbone; or the part whole, as
#'   `list(data = list(url = , contigs = c(chr6 = "NC_000006.12"), names = c("C4A", "C4B")))`,
#'   whose `contigs` give the name the file gives each backbone contig it
#'   names otherwise (a name differing only by a `chr` prefix needs none) and
#'   whose `names` keep only those genes. [geom_bandage_genes()] draws them,
#'   and `vignette("genes")` has a worked example
#' @param haplotype_genes genes on the haplotypes' own contigs, for sequence
#'   the reference's file does not reach, such as a further copy of a gene:
#'   path or URL of a GFF3, GTF or BED file, or a data frame with columns
#'   `contig`, `start` and `end` (0-based, half-open) and `name`. A contig is
#'   named as in the walk, `"HG01978#2#CM089273.1"`, or `"CM089273.1"` where
#'   no other haplotype has a contig of that name. Each gene is outlined and
#'   named on the nodes its haplotype walks off the reference; one that lies mostly on the reference's nodes is left to `genes`, and a
#'   message names it. The spec's `genes.data.names` keeps genes of both files
#' @param haplotypes on a walk file, the `sample#haplotype` walks to cut, every
#'   one when `NULL`. The spec's `data.haplotypes`
#' @param unabridged on a walk file, the haplotypes to read in full. Where
#'   haplotypes carry long extra sequence, such as a repeat array, a region
#'   can be too large to read whole: a cut reads as many haplotypes in full as
#'   it can and draws the rest of that sequence as hollow marks that show only
#'   its length.
#'   - `"auto"`, the default, reads as many as fit
#'   - a character vector reads the haplotypes it names for certain, each by
#'     sample (`"HG002"`), haplotype (`"HG002#1"`) or full walk name
#'     (`"HG002#1#chr6"`), then as many of the others as fit
#'   - `list(only = )` such a vector reads the haplotypes it names for
#'     certain and no others, as `list(only = "HG002#1")`
#'   - `TRUE`, or a lone `"all"`, reads every one for certain, which can be
#'     slow over a dense region
#'   - `FALSE`, or a lone `"none"`, reads none
#'
#'   A message lists the haplotypes `"auto"` or a character vector left
#'   length only. Nothing is said where every one was read, or with `FALSE`
#'   or `list(only = )`, which ask for that. A haplotype read for certain
#'   that is too large to read, or whose sequence could not be read, is an
#'   error, and so is a name that matches no haplotype of the cut, such as a
#'   misspelt sample. The strings `"true"` and `"false"` are refused, and
#'   among several names `"auto"`, `"all"` and `"none"` are names. The spec's
#'   `data.unabridged`, which holds `"all"`, `"none"`, a list of names or
#'   `list(only = )` a list of names
#' @param context on a walk file, bp of reference kept past each end of
#'   `region`; `NULL` keeps what the browser readers keep, gfa-tabix's
#'   `WALK_CONTEXT`. The spec's `data.context`
#' @param frequencies each node's frequency, as a data frame of `name` and
#'   `frequency` such as [vcf_frequencies()] returns, or a numeric vector
#'   named by node. Each stands as given, above 1 too, in place of the node's
#'   `AF` tag and of the share of the graph's haplotypes that pass it, which
#'   the walks give; a node given `NA` is as one not named. The spec's
#'   `data.frequencies`, which the `frequency` field reads
#' @param ... other parts of the spec, such as `nodes`, `links`, `deletions`,
#'   `sites`, `ends`, `labels` and `legend`, and `data`, whose keys join the
#'   ones the arguments state: `data = list(links = "between")` draws, on a
#'   walk file, the links taken by any haplotype between the nodes shown, not
#'   only by those shown, and `data = list(reference = "R")` names the
#'   reference walk, which genes are pinned on.
#'   `layout = list(mode = "force", along = "R")` lays the graph out along
#'   walk R whatever the reference, so layouts that differ only in their
#'   reference or genes share one map. `data = list(nodes = list(url = ))`
#'   names a node table, a TSV whose header starts `node` with a row per node
#'   by its segment name, or `data = list(nodes = <data frame>)` gives one;
#'   each other column becomes a node field, which
#'   `labels = list(nodes = list(field = "label"))` writes on each node and
#'   `nodes = list(encoding = list(color = list(field = )))` may colour by.
#'   `sites = list(small = list(show = TRUE))` draws every
#'   site at any size, and `ends = list(show = FALSE)` draws no tip where a
#'   line continues outside the region
#' @return a `bandage_layout`: tables of the drawing, a row per point of each
#'   stroke, with the grammar's fields as columns (nodes: `node`, `order`,
#'   `depth`, `haplotypes`, `length`, `rank`, `position` with its `start` and
#'   `end`, `frequency`, `lifted`, and `walk`, `sample` and `haplotype`, those
#'   of the walks stepping on the node where they all have one, though under
#'   a lift `walk` is a lane's walk; links: `from`, `to`, `depth`, `haplotypes`,
#'   `skipped`, `lifted`; lanes: `walk`, `lane`, `pass`, `slot`, `progress`,
#'   `position`) beside the resolved `color`, `alpha` and `width`, and a `mark`
#'   naming what paints the row. Under `paths = list(show = TRUE)` a stripe's
#'   row has its `path`, the path's name as the key writes it, and `path_key`
#'   has each striped path's `name`, that `path` and its `color`, which
#'   [autoplot()][autoplot.bandage_layout]'s key lists. Under
#'   `bubbles = list(show = TRUE)`, `halos` has a row per point of each node
#'   inside a bubble, a `stroke` per node, and `halo_ticks` the foot of the
#'   tick over each bubble under 50 bp, which [geom_bandage_halos()] and
#'   [geom_bandage_labels()] draw
#' @export
bandage_layout <- function(gfa, layout = "force", walks = NULL, facet = NULL,
                           ncol = NULL, width = 1000, height = NULL,
                           region = NULL, genes = NULL, haplotypes = NULL,
                           unabridged = "auto", context = NULL,
                           frequencies = NULL, haplotype_genes = NULL, ...) {
  parts <- list(...)
  links <- if (is.null(parts$data$links)) "walked" else parts$data$links
  unabridged <- stated_unabridged(unabridged, !missing(unabridged), parts$data$unabridged)
  parts$data$unabridged <- NULL
  src <- graph_source(gfa, region, haplotypes, unabridged, context, links)
  table <- node_table(parts$data$nodes)
  parts$data$nodes <- NULL
  spec <- graph_spec(
    gfa, layout, walks, facet, ncol, width, height, region, genes,
    haplotypes, unabridged, context, frequencies, parts, table$url
  )
  json <- engine()$call(
    "(source, name, spec, genes, nodes, own) => bandage.figure(source, name, spec, genes, nodes, own).then(JSON.stringify)",
    src$source, src$name, spec, gene_source(spec$genes$data), table$text,
    haplotype_gene_source(haplotype_genes),
    await = TRUE
  )
  d <- jsonlite::fromJSON(json)
  say_length_only(d$message)
  warn_fallbacks(d)
  if (!is.null(d$unbound)) {
    warning(unbound_genes(spec$genes$data$url, d$unbound), call. = FALSE)
  }
  say_haplotype_genes(d$haplotypeGenes)
  d$meta$spec <- jsonlite::fromJSON(d$resolved, simplifyVector = FALSE)
  as_bandage_layout(d, spec)
}

# The spec the arguments state, in the grammar's spelling, lists where JSON
# needs arrays
graph_spec <- function(gfa, layout, walks, facet, ncol, width, height, region,
                       genes, haplotypes, unabridged, context, frequencies, parts,
                       nodes = NULL) {
  data <- Filter(Negate(is.null), list(
    url = gfa,
    format = list(type = if (is_walk_file(gfa)) "walks" else if (is_tabix_graph(gfa)) "tabix" else "gfa"),
    region = if (!is.null(region)) core_region(region),
    haplotypes = if (length(haplotypes)) as.list(haplotypes),
    unabridged = if (!identical(unabridged, "auto")) unabridged,
    context = context,
    frequencies = if (!is.null(frequencies)) frequency_map(frequencies),
    nodes = if (!is.null(nodes)) list(url = nodes)
  ))
  stated <- Filter(Negate(is.null), list(
    width = width,
    height = height,
    data = utils::modifyList(data, if (is.null(parts$data)) list() else parts$data),
    layout = layout_spec(layout),
    walks = if (length(walks)) walk_specs(walks),
    facet = facet_spec(facet, ncol),
    genes = genes_spec(genes)
  ))
  c(stated, parts[setdiff(names(parts), names(stated))])
}

# The anchored layout was named auto before bandage-core 28, whose reader
# refuses the word with the rest of the modes listed first
layout_spec <- function(layout) {
  spec <- if (is.list(layout)) layout else list(mode = layout)
  if (identical(spec$mode, "auto")) {
    stop(
      sprintf(
        'the layout mode "auto" is "anchored" now: write `layout = %s`',
        if (is.list(layout)) 'list(mode = "anchored")' else '"anchored"'
      ),
      call. = FALSE
    )
  }
  spec
}

facet_spec <- function(facet, ncol) {
  if (is.null(facet)) {
    return(NULL)
  }
  spec <- if (is.list(facet)) facet else list(field = facet)
  if (!is.null(ncol)) spec$columns <- ncol
  spec
}

genes_spec <- function(genes) {
  if (is.null(genes)) {
    return(NULL)
  }
  part <- if (is.list(genes)) genes else list(data = list(url = genes))
  data <- part$data
  if (!is.null(data$url)) {
    if (is.null(data$format)) {
      data$format <- list(type = gene_format(data$url))
    }
    if (is.null(data$index)) data$index <- index_of(data$url)
    if (!is.null(data$contigs)) data$contigs <- as.list(data$contigs)
    if (!is.null(data$names)) data$names <- as.list(data$names)
  }
  part$data <- data
  part
}

# The format a gene file's name states, GFF3 where it states none
gene_format <- function(url) {
  named <- function(extension) {
    grepl(sprintf("\\.%s(\\.gz)?$", extension), bare_name(url), ignore.case = TRUE)
  }
  if (named("bed")) "bed" else if (named("gtf")) "gtf" else "gff3"
}

# Each lifted walk as the grammar's entry: a name, or a list whose passes
# stay an array however few there are
walk_specs <- function(walks) {
  lapply(as.list(walks), function(walk) {
    if (!is.list(walk)) {
      return(list(name = walk))
    }
    walk <- Filter(Negate(is.null), walk)
    if (is.data.frame(walk$passes)) {
      passes <- walk$passes
      walk$passes <- lapply(seq_len(nrow(passes)), function(i) as.list(passes[i, , drop = FALSE]))
    }
    walk
  })
}

warn_unmatched <- function(d, missing = unlist(d$unmatched)) {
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

# A stated key the drawing was made without, or drew another way than
# stated, is a warning, once each; what the graph decided for a key left
# unset is not. The names `walks` states that no walk has share one warning,
# with the walks the graph has
warn_fallbacks <- function(d) {
  fallbacks <- d$fallbacks
  said <- fallbacks$level %in% c("unhonoured", "inapplicable")
  unmatched <- said & fallbacks$code %in% "walk-unmatched" & grepl("^walks\\[", fallbacks$path)
  if (any(unmatched)) warn_unmatched(d, unlist(fallbacks$stated[unmatched]))
  for (text in unique(sprintf("%s %s", fallbacks$path, fallbacks$reason)[said & !unmatched])) {
    warning(text, call. = FALSE)
  }
}

listed <- function(x, n) {
  paste0(paste(utils::head(x, n), collapse = ", "), if (length(x) > n) ", ...")
}

# A node table's file and text, from the spec's data.nodes or a data frame,
# which is written to a TSV first
node_table <- function(nodes) {
  if (is.null(nodes)) {
    return(list())
  }
  url <- if (!is.data.frame(nodes)) {
    nodes$url
  } else {
    if (names(nodes)[1] != "node") {
      stop("a node table's first column is node, not ", names(nodes)[1], call. = FALSE)
    }
    file <- tempfile(fileext = ".tsv")
    nodes[[1]] <- plain_names(nodes[[1]])
    utils::write.table(nodes, file, sep = "\t", quote = FALSE, row.names = FALSE, na = "")
    file
  }
  list(url = url, text = read_text(url))
}

frequency_map <- function(x) {
  if (is.data.frame(x)) x <- stats::setNames(x$frequency, plain_names(x$name))
  as.list(x[!is.na(x)])
}

# Segment names as the GFA writes them: a number in full, where R writes
# 100000 as 1e+05
plain_names <- function(x) {
  if (is.numeric(x)) {
    named <- vapply(x, format, "", scientific = FALSE, trim = TRUE, digits = 15)
    replace(named, is.na(x), NA)
  } else {
    as.character(x)
  }
}

# What the engine reads the genes from: a bgzipped file by range request
# through its index, or a file's text
gene_source <- function(data) {
  if (is.null(data$url)) {
    return(NULL)
  }
  names <- if (length(data$contigs)) list(refNames = data$contigs)
  format <- data$format$type
  if (!is.null(data$index)) {
    return(c(list(file = data$url, index = data$index, format = format), names))
  }
  c(list(text = read_text(data$url), format = format), names)
}

# What the engine reads the haplotypes' own genes from: a file's text, or a
# data frame's rows as BED
haplotype_gene_source <- function(genes) {
  if (is.null(genes)) {
    return(NULL)
  }
  if (!is.data.frame(genes)) {
    return(list(text = read_text(genes), format = gene_format(genes)))
  }
  missing <- setdiff(c("contig", "start", "end", "name"), names(genes))
  if (length(missing)) {
    stop("haplotype_genes has no column ", paste(missing, collapse = ", "), call. = FALSE)
  }
  whole <- function(x) format(x, scientific = FALSE, trim = TRUE)
  rows <- paste(genes$contig, whole(genes$start), whole(genes$end), genes$name, sep = "\t")
  list(text = paste(rows, collapse = "\n"), format = "bed")
}

# Warns where no gene of the file is on a haplotype of the cut, and where a
# contig's name is that of several, and names the genes left to the reference's
# own file
say_haplotype_genes <- function(found) {
  if (length(found$missed)) {
    warning(
      "no sequence in haplotype_genes names a haplotype's contig in the graph; it has ",
      listed(found$missed, 4),
      ". Name each as its walk does, such as \"HG01978#2#CM089273.1\"",
      call. = FALSE
    )
  }
  if (length(found$shared)) {
    warning(
      "more than one haplotype in the graph has a contig named ",
      listed(found$shared, 4),
      ", so the genes haplotype_genes has there are not drawn. ",
      "Name each as its walk does, such as \"HG01978#2#CM089273.1\"",
      call. = FALSE
    )
  }
  if (length(found$onReference)) {
    message(
      "on the reference's nodes, so left to `genes`: ",
      paste(unique(found$onReference), collapse = ", ")
    )
  }
}

unbound_genes <- function(genes, unbound) {
  has <- unbound$names
  found <- vapply(unbound$contigs, same_chromosome, "", names = has)
  known <- found[!is.na(found)]
  pairs <- function(contigs, names) paste(sprintf('"%s" = "%s"', contigs, names), collapse = ", ")
  advice <- if (length(known)) {
    sprintf(
      "Give the genes' data contigs the file's name for each, as list(data = list(url = , contigs = c(%s)))",
      pairs(names(known), known)
    )
  } else {
    sprintf(
      "Give the genes' data contigs the file's name for each, as list(data = list(url = , contigs = c(%s))), with a name from the file in place of each <name>",
      pairs(unbound$contigs, "<name>")
    )
  }
  sprintf(
    "no sequence in %s names %s%s. %s",
    genes,
    paste(unbound$contigs, collapse = ", "),
    if (length(has)) paste("; it has", listed(has, 4)) else "",
    advice
  )
}

# The chromosome a sequence name states, lower case: the 6 of chr6, of
# GRCh38#0#chr6, and of NC_000006.12, a human RefSeq chromosome
chromosome_of <- function(name) {
  bare <- tolower(sub("^.*#", "", name))
  refseq <- regmatches(bare, regexec("^nc_0000(\\d\\d)\\.\\d+$", bare))[[1]]
  n <- as.integer(refseq[2])
  if (length(refseq) && n >= 1 && n <= 24) {
    c(1:22, "x", "y")[n]
  } else if (grepl("^nc_012920\\.\\d+$", bare)) {
    "m"
  } else {
    sub("^mt$", "m", sub("^(chromosome|chrom|chr)[_ ]?", "", bare))
  }
}

# The one name among `names` for the contig's chromosome, NA where none or
# several state it
same_chromosome <- function(contig, names) {
  chromosome <- chromosome_of(contig)
  same <- names[vapply(names, chromosome_of, "") == chromosome]
  if (nzchar(chromosome) && length(same) == 1) same else NA_character_
}

# The engine reads the file's directory, `.idx` after its name, by the same
# location
walk_request <- function(file, region, haplotypes, unabridged, context, links) {
  c(
    list(file = file, links = links, unabridged = unabridged),
    if (!is.null(context)) list(context = context),
    if (length(haplotypes)) list(haplotypes = as.list(haplotypes)),
    parse_region(region)
  )
}

names_haplotypes <- function(x) {
  is.character(x) && length(x) > 0 && !anyNA(x) && all(nzchar(x))
}

# The names a vector or a spec's list of strings gives, NULL for anything else
haplotype_names <- function(x) {
  named <- if (is.list(x) && is.null(names(x))) unlist(x) else x
  if (names_haplotypes(named)) named
}

# R's `unabridged`, or a spec's `data.unabridged`, as the value the walk file
# reader and the spec take: "auto", "all", "none", names as an array however
# few there are, or `only` such an array. A lone word counts in any case;
# among several names it is a name
unabridged_option <- function(unabridged) {
  flag <- is.logical(unabridged) && length(unabridged) == 1 && !is.na(unabridged)
  named <- haplotype_names(unabridged)
  only <- if (is.list(unabridged) && identical(names(unabridged), "only")) haplotype_names(unabridged$only)
  lone <- if (length(named) == 1) tolower(named) else ""
  if (lone %in% c("true", "false")) {
    stop(
      sprintf('`unabridged = "%s"` is a string: write `unabridged = %s`', named, toupper(lone)),
      call. = FALSE
    )
  }
  if (!flag && is.null(named) && is.null(only)) {
    stop(
      '`unabridged` is "auto"; TRUE or "all"; FALSE or "none"; a character vector of haplotypes to read in full, ',
      'each a sample, a sample#haplotype or a full walk name, such as c("HG002", "HG00097#1"); ',
      "or list(only = ) such a vector, to read no others; it was ",
      paste(utils::capture.output(utils::str(unabridged, give.head = TRUE)), collapse = " "),
      call. = FALSE
    )
  }
  if (isTRUE(unabridged) || lone == "all") {
    "all"
  } else if (isFALSE(unabridged) || lone == "none") {
    "none"
  } else if (lone == "auto") {
    "auto"
  } else if (is.null(only)) {
    as.list(named)
  } else {
    list(only = as.list(only))
  }
}

# The argument and the spec's `data.unabridged` as one value, refused where
# both are stated and differ
stated_unabridged <- function(unabridged, given, data) {
  argument <- unabridged_option(unabridged)
  if (is.null(data)) {
    argument
  } else {
    spec <- unabridged_option(data)
    if (given && !identical(argument, spec)) {
      stop("`unabridged` and `data = list(unabridged = )` state different haplotypes to read in full; give one", call. = FALSE)
    }
    spec
  }
}

say_length_only <- function(text) {
  if (length(text) == 1 && nzchar(text)) message(text)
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
  c("panel", "node", "mark", "x", "y", "angle", "back", "side", "width", "color", "alpha", "lifted"),
  function(column) NULL
)

# A row's own alpha, and `fade`, the share of it a lift leaves a faded row,
# which the geoms lay under the rest against the background as they draw
faded_by <- function(x, faded_alpha) {
  x$lifted <- as.logical(x$lifted)
  x$fade <- ifelse(x$lifted, 1, faded_alpha)
  x$alpha <- x$alpha / x$fade
  x
}

# y down, as on screen, becomes y up, and the panels become a factor in the
# order the core placed them. A node's row takes the node's fields from
# nodeInfo, beside its own position, which is its piece's middle where the
# position ramp paints the node in pieces
as_bandage_layout <- function(d, spec) {
  panels <- frame(d$panels)
  upright <- function(x, flip = "y") {
    for (col in flip) x[[col]] <- -x[[col]]
    if (!is.null(x$panel)) x$panel <- factor(x$panel, levels = panels$panel)
    x
  }
  fade <- d$fadedAlpha

  info <- frame(d$nodeInfo)
  nodes <- faded_by(upright(frame(d$nodes), c("y", "ny")), fade)
  extra <- setdiff(names(info), names(nodes))
  nodes[extra] <- info[match(nodes$node, info$node), extra]
  if (!is.null(info$walk) && length(spec$walks) == 0) {
    laneless <- is.na(nodes$walk)
    nodes$walk[laneless] <- info$walk[match(nodes$node[laneless], info$node)]
  }
  edges <- faded_by(upright(frame(d$edges), c("y0", "cy0", "cy1", "y1", "ny", "ny1")), fade)
  arrows <- faded_by(upright(frame(d$arrows), c("y", "angle")), fade)
  tips <- faded_by(upright(frame(if (is.null(d$tips)) no_tips else d$tips), c("y", "angle")), fade)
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
  graph_key_marks <- frame(d$meta$graphKeyMarks)
  path_key <- frame(d$pathKey)
  halos <- upright(frame(d$halos))
  halo_ticks <- upright(frame(d$haloTicks))
  pane <- list(x = c(d$pane$minX, d$pane$maxX), y = -c(d$pane$maxY, d$pane$minY))

  structure(
    list(
      nodes = nodes, edges = edges, arrows = arrows, tips = tips, rows = rows,
      panels = panels, keys = keys, genes = genes, exons = exons,
      labels = labels, passes = passes, pass_runs = pass_runs, pass_bars = pass_bars,
      sites = sites, graph_key = graph_key, graph_key_marks = graph_key_marks,
      path_key = path_key, halos = halos, halo_ticks = halo_ticks,
      pane = pane, spec = spec, meta = d$meta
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
    cat(folded, if (any(nzchar(x$sites$nodes))) '; sites = list(small = list(show = TRUE)) draws the nodes', "\n", sep = "")
  }
  invisible(x)
}
