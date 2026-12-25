#!/usr/bin/env Rscript
# Draws the directories build-synteny-rows.py writes, each to <directory>.png:
#
#   draw-synteny-rows.R [--repeats] <directory> ...
#
# Each row is a haplotype with its own genes on it, or with --repeats the
# repeats of its tandem array, all at one scale. A gene that differs from
# GRCh38's, or is only like one, is pale. Needs ggjbrowse.
suppressMessages({
  library(ggplot2)
  library(ggjbrowse)
})

HUES <- c("#0072B2", "#D55E00", "#009E73", "#CC79A7", "#E69F00", "#56B4E9",
  "#882255", "#999933", "#332288", "#44AA99", "#661100", "#6699CC", "#AA4466",
  "#117733", "#DDCC77", "#888888")
JOINS <- c(one = "#F4A3A0", several = "#B9B4D6", array = "#C9C9C9")

base_name <- function(name) sub("(-like)?( part| differs)?$", "", name)
ordinal <- function(colors) {
  list(type = "ordinal", domain = as.list(names(colors)),
    range = as.list(unname(colors)))
}

rows_figure <- function(dir, repeats = FALSE) {
  rows <- read.delim(file.path(dir, "rows.tsv"))
  span <- rows$end - rows$start
  bed <- file.path(dir, sprintf("%s.%s.bed", sub("#", ".", rows$hap),
    if (repeats) "repeats" else "genes"))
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
        labels = by_row(sprintf("%s, %s kb", sub("#0$", "", rows$hap), kb))),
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
  m$keys$genes <- NULL
  autoplot(m) + theme(legend.position = "none",
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(4, 6, 6, 4))
}

args <- commandArgs(TRUE)
repeats <- "--repeats" %in% args
for (dir in setdiff(args, "--repeats")) {
  n <- nrow(read.delim(file.path(dir, "rows.tsv")))
  ggsave(paste0(sub("/+$", "", dir), ".png"), rows_figure(dir, repeats),
    width = 11, height = 0.72 * n + 0.35, dpi = 110)
}
