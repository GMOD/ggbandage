# ggbandage

R ggplot2 style plotting of
[Bandage](https://github.com/rrwick/Bandage), the assembly graph viewer
by Ryan Wick and colleagues ([Wick et
al. 2015](https://doi.org/10.1093/bioinformatics/btv383)).

- The layouts come from
  [`@jbrowse/bandage-core`](https://github.com/GMOD/bandage-core), the
  engine behind panbandage and the JBrowse graph genome viewer
- Figures are ordinary ggplot2 plots, so scales, themes, `patchwork` and
  vector output work as usual
- ggbandage is a [GMOD](https://gmod.org) project, like
  [JBrowse](https://jbrowse.org)

The package is not on CRAN yet, so install it from GitHub:

``` r

pak::pak("GMOD/ggbandage")
```

## Usage

``` r

library(ggbandage)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
kiv2 <- "chr6:160,616,004-160,646,753"

g <- bandage_layout(
  walks,
  region = kiv2, haplotypes = "HG00097#1",
  walks = c("GRCh38", "HG00097#1"),
  facet = "walk", ncol = 2
)
autoplot(g)
```

![GRCh38 and HG00097#1 at LPA’s KIV-2 repeat, a panel each, shaded
yellow to red along each walk: HG00097#1 walks a 22 kb loop that GRCh38
skips](https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/kiv2_walks.png)

GRCh38 and HG00097#1 at LPA’s KIV-2 repeat, a panel each, shaded yellow
to red along each walk: HG00097#1 walks a 22 kb loop that GRCh38 skips

- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  lays the graph out as Bandage does and returns its nodes, edges and
  walks as data frames, which
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  draws
- `walks` draws each named walk along its path, shaded from start to end
- `facet = "walk"` puts each walk in a separate panel

## Genes

`genes` takes a GFF3, GTF or BED file of the reference’s genes. The
figure then outlines each exon in gold on the reference nodes that hold
it and names each gene:

``` r

index <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38.anchored.graph.bed.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

g <- bandage_layout(
  index,
  region = "chr6:31,978,000-32,040,000", genes = genes, width = 840, height = 400
)
autoplot(g)
```

![The complement C4 region as a force-directed graph, GRCh38 coloured by
position with the exons of C4A and C4B outlined in gold and its genes
named from C2 to TNXB: a dashed edge runs from C4A to C4B past the
sequence between
them](https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/c4_genes.png)

The complement C4 region as a force-directed graph, GRCh38 coloured by
position with the exons of C4A and C4B outlined in gold and its genes
named from C2 to TNXB: a dashed edge runs from C4A to C4B past the
sequence between them

[`bandage_walk_rows()`](https://gmod.org/ggbandage/reference/bandage_walk_rows.md)
takes the same file and draws a box round each gene on the reference’s
row. [Genes](https://gmod.org/ggbandage/articles/genes.html) covers the
file, contig names, choosing and restyling genes, and the limitations.

## Gallery

[TABLE]

More, with code, in [the
gallery](https://gmod.org/ggbandage/articles/gallery.html).

## Loading data

- **A GFA file**, local or from a URL, with or without walks:
  `bandage_layout("graph.gfa")`
- **A region of a whole-genome pangenome**, read from a
  [gfa-to-tabix](https://github.com/GMOD/gfa-to-tabix#haplotype-paths)
  index with `region`. The Usage example reads the HPRC v2.1 index
  hosted on jbrowse.org
- **Your own pangenome**: install gfa-to-tabix 5.0 or later from its
  [releases](https://github.com/GMOD/gfa-to-tabix/releases) and index
  it:

``` console
vg convert -f graph.gbz > graph.gfa
gfa-to-tabix graph.gfa --walks --refs GRCh38 -o graph
```

- `--refs GRCh38` means `region` is given in GRCh38 coordinates
- `haplotypes` picks walks by the `sample#haplotype` part of their
  [PanSN](https://github.com/pangenome/PanSN-spec) name
- `unabridged` chooses the haplotypes to read in full. Where haplotypes
  carry long extra sequence, such as a repeat array, a region can be too
  large to read whole. ggbandage reads as many haplotypes in full as it
  can, draws the rest of that sequence as hollow marks that show only
  its length, and lists those haplotypes in a message.
  `unabridged = "HG002#1"` reads one for certain and then as many others
  as fit, and `unabridged = list(only = "HG002#1")` reads that one and
  no others

## Docs

- [Gallery](https://gmod.org/ggbandage/articles/gallery.html): every
  figure with its code

- [Your own
  data](https://gmod.org/ggbandage/articles/region-pangenomes.html):
  building, hosting and exporting a region of a graph

- [Layout
  options](https://gmod.org/ggbandage/articles/layout-options.html):
  walks, facets, layouts, scales and the spec

- [Genes](https://gmod.org/ggbandage/articles/genes.html): adding a gene
  file, what the figure gains and how to restyle it

- [Walk rows](https://gmod.org/ggbandage/articles/walk-rows.html): how
  to read the walk-row bars

- [Reference](https://gmod.org/ggbandage/reference/): every function and
  its arguments

## See also

Other web tools

- [panbandage](https://github.com/GMOD/panbandage): the same graphs in a
  web browser
- [jbrowse-plugin-graphgenomeviewer](https://github.com/GMOD/jbrowse-plugin-graphgenomeviewer):
  the same graphs in JBrowse 2

Other R packages

- [ggtubemap](https://github.com/GMOD/ggtubemap): tube maps of a region
  exported with
  [`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
- [ggjbrowse](https://github.com/GMOD/ggjbrowse): gene tracks to stack
  above these figures

JBrowse tutorials

- [Pangenome tutorials on
  jbrowse.org](https://jbrowse.org/jb2/docs/tutorials/#pangenomes)

How it works

- [Libraries we use,
  etc.](https://github.com/GMOD/ggbandage/blob/main/docs/developing.md#how-ggbandage-works)

## License

GPL-3.0-or-later, the license of
[bandage-core](https://github.com/GMOD/bandage-core),
[Bandage](https://github.com/rrwick/Bandage) and
[OGDF](https://www.ogdf.uni-osnabrueck.de/).
