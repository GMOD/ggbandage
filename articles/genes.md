# Genes

Give
[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
a gene file of the reference and the figure shows where the genes lie on
the graph. Each exon is outlined in gold on the reference nodes that
hold it, and each gene is named in a label with a line to the gene.
[`bandage_walk_rows()`](https://gmod.org/ggbandage/reference/bandage_walk_rows.md)
takes the same file and draws a box round each gene on the reference’s
row.

## A worked example: C4A and C4B

The complement genes C4A and C4B lie in a tandem repeat in the MHC. This
layout reads the region from the HPRC graph’s index on jbrowse.org, with
no genes:

``` r

library(ggbandage)

index <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38.anchored.graph.bed.gz"
c4 <- "chr6:31,978,000-32,040,000"

g <- bandage_layout(index, region = c4, width = 840, height = 400)
autoplot(g)
```

![The C4 region as a force-directed graph with no genes: GRCh38 runs
from red at the left to magenta at the upper right, a black edge skips
part of it, and charcoal loops of non-reference sequence hang
below](genes_c4_plain.png)

The C4 region as a force-directed graph with no genes: GRCh38 runs from
red at the left to magenta at the upper right, a black edge skips part
of it, and charcoal loops of non-reference sequence hang below

The graph has a black edge that skips part of GRCh38, and a reader
cannot tell which genes lie in that part. Add `genes`, here the RefSeq
GFF3 that jbrowse.org hosts for hg38:

``` r

genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

g <- bandage_layout(index, region = c4, genes = genes, width = 840, height = 400)
autoplot(g)
```

![The same graph with genes: gold outlines along GRCh38 and fourteen
gene labels from C2 at the left to TNXB at the upper right, with C4A
before the black edge and C4B after it](genes_c4.png)

The same graph with genes: gold outlines along GRCh38 and fourteen gene
labels from C2 at the left to TNXB at the upper right, with C4A before
the black edge and C4B after it

The layout is the same, and the figure gains:

- **Gold outlines** round each stretch of reference node under an exon.
  The charcoal loops have none, because the file annotates GRCh38 and
  those nodes are not on GRCh38
- **A label for each gene**, in italics, with a line to the gene where
  the label is set apart from it. The black edge now reads as a route
  from C4A to C4B that leaves out one copy of the repeat
- **A key entry**, `exon`, beside a gold outline

ggbandage reads the genes under the graph from the 40 MB file through
the file’s index, and the whole layout takes about a second.

## The gene file

`genes` is the path or URL of one GFF3, GTF or BED file of genes on the
graph’s reference.

- **The file can be plain, gzipped or bgzipped.** ggbandage looks for a
  `.tbi` or `.csi` index beside a file. With an index it reads the part
  of the file under the graph. With none it reads the whole file, which
  suits a file of one region or a small genome
- **The format is read from the name.** A name that ends in `.bed` or
  `.bed.gz` is BED, one that ends in `.gtf` or `.gtf.gz` is GTF, and any
  other is GFF3. For a file named otherwise, state the format:
  `genes = list(data = list(url = "genes.txt", format = list(type = "gtf")))`
- **The graph needs a reference path**, because genes are placed by
  reference position. A walk file, a segment index and a GFA with a
  reference walk have one
- **One file per layout.** To draw genes from two files, join them into
  one

bandage-core reads the file, and its [genes
page](https://github.com/GMOD/bandage-core/blob/main/docs/genes.md#the-gene-file)
lists the rows of each format that make a gene and its exons.

## Contig names

The file’s sequence names have to match the graph’s reference. `chr6` in
the file matches a reference path named `GRCh38#0#chr6`, and so does
`6`. A file that names the contig another way, as NCBI’s GFF3 files do
with RefSeq accessions, draws no genes, and
[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
warns:

    no sequence in GCF_000001405.40_GRCh38.p14_genomic.gff.gz names chr6; it has
    NC_000001.11, NC_000002.12, NC_000003.12, NC_000004.12, .... Give the genes'
    data contigs the file's name for each, as list(data = list(url = , contigs =
    c("chr6" = "NC_000006.12")))

The warning pairs each contig with the file’s name for the same
chromosome where it finds one, as it does for a human RefSeq accession.
Where it finds none, it writes `<name>` in the pair and you choose from
the names it lists. Pass `genes` as a list, with the file under
`data$url`:

``` r

refseq <- list(data = list(
  url = "GCF_000001405.40_GRCh38.p14_genomic.gff.gz",
  contigs = c(chr6 = "NC_000006.12")
))
g <- bandage_layout(index, region = c4, genes = refseq)
```

## Which genes are drawn and named

A gene’s name is the `Name` attribute of its GFF3 row, `gene_name` in a
GTF, or column 4 of a BED row; bandage-core’s [genes
page](https://github.com/GMOD/bandage-core/blob/main/docs/genes.md#gene-names)
has the full order. A gene whose name is an identifier, such as
`LOC105378878` or `ENSG00000198670`, keeps its outlines and gets no
label, unless no gene in the figure has a symbol.

The figure above has fourteen labels. To draw fewer genes, list them in
`names`, each by its name in the file:

``` r

two <- list(data = list(url = genes, names = c("C4A", "C4B")))
g <- bandage_layout(index, region = c4, genes = two, width = 840, height = 400)
autoplot(g)
```

![The same graph with only C4A and C4B outlined in gold and
labelled](genes_c4_named.png)

The same graph with only C4A and C4B outlined in gold and labelled

`list(show = FALSE, data = list(url = genes))` draws no genes and keeps
the file in the layout’s spec.

## Restyling the genes

[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
adds
[`geom_bandage_genes()`](https://gmod.org/ggbandage/reference/geom_bandage_genes.md)
when the layout has genes. To change how they look, build the plot from
layers and give the geom arguments:

- `outline` is the px the outline reaches past each side of a node, 3 by
  default
- `colour` is the colour of the outlines and the label borders
- `key` is the key entry’s text, or `NULL` for no entry

The layout holds the genes as two data frames, and the geom draws what
is in them:

- `g$genes` has a row per gene, with its `gene` name, its `label`, the
  `bp` of the gene and `covered`, the share of the gene in the graph.
  Drop a row and that gene gets no label
- `g$exons` has the points of each outline, with the `gene` and the
  `node`. Drop a gene’s rows and it gets no outline

The code below labels the twelve genes that lie whole in the graph and
draws wider blue outlines:

``` r

library(ggplot2)

g <- bandage_layout(index, region = c4, genes = genes, width = 840, height = 400)
g$genes <- g$genes[g$genes$covered == 1, ]

ggplot(g) +
  geom_bandage_edges(over_nodes = FALSE) +
  geom_bandage_nodes() +
  geom_bandage_edges(over_nodes = TRUE) +
  geom_bandage_genes(outline = 5, colour = "#0072B2", key = "RefSeq exon") +
  coord_fixed(xlim = g$pane$x, ylim = g$pane$y, expand = FALSE) +
  theme_void() +
  theme(legend.position = "bottom")
```

![The C4 graph drawn from layers, exons outlined in wide blue and twelve
genes named; C2 and TNXB, which the region cuts, are outlined and have
no label](genes_c4_styled.png)

The C4 graph drawn from layers, exons outlined in wide blue and twelve
genes named; C2 and TNXB, which the region cuts, are outlined and have
no label

Add
[`geom_bandage_genes()`](https://gmod.org/ggbandage/reference/geom_bandage_genes.md)
after the nodes and edges: each outline is a ring drawn over them, clear
of the node’s ink and of any walks lifted on it, and `outline` is the
ring’s width in px.

## Genes on walk rows

[`bandage_walk_rows()`](https://gmod.org/ggbandage/reference/bandage_walk_rows.md)
takes `genes` in the same forms.
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
draws a box round each gene on the reference’s row, with its name above,
and adds `gene on GRCh38` to the key. At the salivary amylase locus the
boxes show which gene copies lie under the repeat that the haplotypes
below have more or fewer copies of:

``` r

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
amylase <- c("HG00128#1", "CHM13#0", "HG00097#2", "HG002#1", "HG00099#1", "HG00097#1", "HG00099#2")
amy <- list(data = list(url = genes, names = c("AMY2B", "AMY2A", "AMY1A", "AMY1B", "AMY1C")))

rows <- bandage_walk_rows(walks, "chr1:103,540,000-103,780,000", haplotypes = amylase, genes = amy)
autoplot(rows)
```

![Walk rows at the amylase locus: GRCh38’s 240 kb row on top has a box
named for each of AMY2B, AMY2A, AMY1A, AMY1B and AMY1C, and the seven
haplotype rows below, from 474 kb to 146 kb, have
none](genes_amylase_rows.png)

Walk rows at the amylase locus: GRCh38’s 240 kb row on top has a box
named for each of AMY2B, AMY2A, AMY1A, AMY1B and AMY1C, and the seven
haplotype rows below, from 474 kb to 146 kb, have none

- The file annotates the reference, so the other rows have no boxes
- `rows$genes` has a row per box, with `xmin` and `xmax` in bp along the
  row. Drop a row and that gene is not drawn
- Where two names would overlap, one is left out. Narrow the genes with
  `names` to choose which are named

## Genes on a haplotype’s own sequence

A gene file of the reference names nothing on sequence the reference
lacks. HG01978#2 has three copies of C4 and GRCh38 has two, and
Minigraph-Cactus stores the third as new sequence, so it is drawn as a
loop with no gene on it. Pass the haplotype’s own genes as
`haplotype_genes` to outline and name them there:

``` r

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
own <- data.frame(
  contig = "HG01978#2#CM089273.1",
  start = c(31914379, 31947070, 31979808),
  end = c(31935004, 31967695, 32000433),
  name = c("C4A", "C4B", "C4B")
)
g <- bandage_layout(
  walks,
  region = "chr6:31,972,047-32,055,647", haplotypes = "HG01978#2",
  walks = c("GRCh38", "HG01978#2"), haplotype_genes = own,
  genes = list(data = list(url = genes, names = c("C4A", "C4B"))), width = 900, height = 260
)
autoplot(g)
```

- `haplotype_genes` is a data frame, or a GFF3, GTF or BED file, whose
  sequences are named as in the walk, `HG01978#2#CM089273.1`, or by the
  contig alone where only one haplotype has a contig of that name.
  Positions are on the contig, 0-based in a data frame
- The label is the gene’s name and its haplotype, `C4A · HG01978#2`
- A gene that lies mostly on the reference’s nodes, as this haplotype’s
  other two copies do, is left to `genes`, and a message names it
- The genes here are from aligning the RefSeq mRNAs of C4A and C4B to
  the haplotype’s GenBank sequence with minimap2, which owes nothing to
  the graph. The name of a gene in a repeat should come from the
  sequence, since a graph can align a copy to the wrong one or to none

## Limitations

- **Nodes are not coloured by gene.** Genes are drawn as outlines and
  labels over the node colours
- **ggbandage finds no genes itself.** It draws the files you pass:
  `genes` on the reference, and `haplotype_genes` on sequence off it. A
  haplotype’s genes can be made by lifting the reference’s onto each
  assembly with [Liftoff](https://github.com/agshumate/Liftoff).
  JBrowse’s [C. elegans pangenome
  tutorial](https://jbrowse.org/jb2/docs/tutorials/pangenome_celegans/#lane-genes)
  does that for 39 strains and colours each lifted gene by its identity
  to the reference gene. A lifted gene is the reference’s model placed
  on the strain, not an annotation of the strain
- **Transcripts are merged.** A gene is drawn as the union of its
  transcripts’ exons, with no CDS and UTR distinction
- **Only the reference’s row has genes in walk rows**, as boxes over
  whole genes, without exons
