#!/usr/bin/env Rscript
# Draws the directories build-synteny-rows.py writes, each to <directory>.png:
#
#   draw-synteny-rows.R [--repeats | --arrows] [--genes=AMY1,AMY2A] <directory> ...
#
# Each row is a haplotype with its own genes on it, all at one scale. A gene
# that differs from GRCh38's, or is only like one, is pale. Needs ggjbrowse.
#
#   --repeats   the repeats of each row's tandem array, in place of genes
#   --arrows    each gene as one arrow, where a region is too wide to see exons
#   --genes=    only the genes of these names
suppressMessages({
  library(ggplot2)
  library(ggjbrowse)
})

HUES <- c("#0072B2", "#D55E00", "#009E73", "#CC79A7", "#E69F00", "#56B4E9",
  "#882255", "#999933", "#332288", "#44AA99", "#661100", "#6699CC", "#AA4466",
  "#117733", "#DDCC77", "#888888")
JOINS <- c(one = "#F4A3A0", several = "#B9B4D6", array = "#C9C9C9")
JOIN_WORDS <- c(one = "each other's best match",
  several = "best match, but another place matches as well",
  array = "repeat arrays, joined whole")

base_name <- function(name) sub("(-like)?( part| differs)?$", "", name)
ordinal <- function(colors) {
  list(type = "ordinal", domain = as.list(names(colors)),
    range = as.list(unname(colors)))
}

# A row's BED file cut to the genes wanted, and to its first six columns where
# each gene is to be one arrow, with no exons
drawn_genes <- function(file, only, arrows) {
  if (is.null(only) && !arrows || !file.size(file)) return(file)
  genes <- read.delim(file, header = FALSE, colClasses = "character")
  if (!is.null(only)) genes <- genes[base_name(genes$V4) %in% only, ]
  if (arrows) genes <- genes[1:6]
  out <- tempfile(fileext = ".bed")
  write.table(genes, out, sep = "\t", quote = FALSE, row.names = FALSE,
    col.names = FALSE)
  out
}

rows_figure <- function(dir, repeats = FALSE, arrows = FALSE, only = NULL) {
  rows <- read.delim(file.path(dir, "rows.tsv"))
  span <- rows$end - rows$start
  bed <- file.path(dir, sprintf("%s.%s.bed", sub("#", ".", rows$hap),
    if (repeats) "repeats" else "genes"))
  if (!repeats) bed <- vapply(bed, drawn_genes, "", only, arrows)
  has <- file.size(bed) > 0
  names <- unique(base_name(unlist(lapply(bed[has],
    function(f) read.delim(f, header = FALSE)$V4))))
  colors <- setNames(rep_len(HUES, length(names)), names)
  by_row <- function(x) as.list(setNames(x, rows$hap))
  stretch <- sprintf("%s:%.0f-%.0f", rows$contig, rows$start + 1, rows$end)
  kb <- format(round(span / 1e3, if (max(span) < 5e4) 1 else 0), trim = TRUE)

  m <- jbrowse_multiway(
    list(type = "PAFAdapter",
      pafLocation = list(uri = normalizePath(file.path(dir, "ribbons.paf"))),
      assemblyNames = as.list(rows$hap), attributeColumns = list("rp"),
      assemblyNameToPanSN = by_row(rows$hap)),
    region = sprintf("%s:%.0f-%.0f", rows$contig[1], rows$start[1] + 1,
      rows$start[1] + max(span)),
    anchor = rows$hap[1], lanes = rows$hap[-1],
    genes = if (any(has)) by_row(bed)[has],
    display = list(
      height = 62 * nrow(rows),
      rows = list(spans = by_row(stretch),
        labels = by_row(paste0(sub("#0$", "", rows$hap), ", ", if (repeats) {
          sprintf("%d repeats", rows$repeats)
        } else {
          sprintf("%s kb", kb)
        }))),
      encoding = list(color = if (length(names) > 1) {
        list(field = "name", scale = ordinal(colors))
      } else {
        list(value = HUES[1])
      }),
      ribbons = list(encoding = list(color = list(field = "rp",
        scale = ordinal(JOINS))))))
  if (nrow(m$genes)) {
    base <- base_name(m$genes$name)
    fill <- if (length(names) > 1) unname(colors[base]) else HUES[1]
    m$genes$color <- ifelse(base == m$genes$name, fill,
      grDevices::adjustcolor(fill, 0.45))
    m$genes$utr_color <- m$genes$color
    if (repeats) m$genes$name <- NA_character_
  }
  # The rows name their genes, so only the kinds of repeat need a key
  m$keys$genes <- if (repeats) structure(
    data.frame(label = names, color = unname(colors)),
    title = "Repeats by likeness:", alpha = 1)
  # ggjbrowse's own key lists only the joins of the second row to GRCh38's
  joins <- JOINS[tolower(JOINS) %in% tolower(m$ribbons$color)]
  faded <- function(color) {
    rgb(colorRamp(c("white", color))(max(m$ribbons$alpha)), maxColorValue = 255)
  }
  m$keys$ribbons <- structure(
    data.frame(label = unname(JOIN_WORDS[names(joins)]),
      color = vapply(joins, faded, "", USE.NAMES = FALSE)),
    title = "Joined to the row above:", alpha = 1)
  autoplot(m) + theme(legend.position = "bottom",
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(4, 6, 6, 4))
}

args <- commandArgs(TRUE)
options <- startsWith(args, "--")
only <- sub("^--genes=", "", grep("^--genes=", args, value = TRUE))
only <- if (length(only)) strsplit(only, ",")[[1]]
for (dir in args[!options]) {
  n <- nrow(read.delim(file.path(dir, "rows.tsv")))
  ggsave(paste0(sub("/+$", "", dir), ".png"), rows_figure(dir,
    "--repeats" %in% args, "--arrows" %in% args, only),
    width = 11, height = 0.72 * n + 0.65, dpi = 110)
}
