# Draws the Genes vignette's figures, vignettes/genes_*.png, from the hosted
# files, with the code the vignette shows:
#   Rscript scripts/genes-figures.R

pkgload::load_all(quiet = TRUE)
library(ggplot2)

index <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38.anchored.graph.bed.gz"
walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"
c4 <- "chr6:31,978,000-32,040,000"

saved <- function(name, plot, height = 5) {
  ggsave(
    file.path("vignettes", paste0("genes_", name, ".png")), plot,
    width = 9, height = height, dpi = 150, bg = "white"
  )
}

saved("c4_plain", autoplot(bandage_layout(index, region = c4, width = 840, height = 400)))

g <- bandage_layout(index, region = c4, genes = genes, width = 840, height = 400)
saved("c4", autoplot(g))

two <- list(data = list(url = genes, names = c("C4A", "C4B")))
saved("c4_named", autoplot(bandage_layout(index, region = c4, genes = two, width = 840, height = 400)))

g$genes <- g$genes[g$genes$covered == 1, ]
saved(
  "c4_styled",
  ggplot(g) +
    geom_bandage_edges(over_nodes = FALSE) +
    geom_bandage_nodes() +
    geom_bandage_edges(over_nodes = TRUE) +
    geom_bandage_genes(outline = 5, colour = "#0072B2", key = "RefSeq exon") +
    coord_fixed(xlim = g$pane$x, ylim = g$pane$y, expand = FALSE) +
    theme_void() +
    theme(legend.position = "bottom")
)
