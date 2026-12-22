# Each walk as a row of blocks, joined where adjacent rows share a node

Synteny rows: every walk on one bp scale from its own first base, a row
of block arrows each pointing the way the walk reads it, coloured by the
gene it helps build. Grey ribbons join sequence on the same graph node
in adjacent rows: straight where the rows hold it at the same place,
slanted where it sits further along one of them, and twisted where they
read it in opposite directions. Unlike
[`bandage_walk_rows()`](https://gmod.org/ggbandage/reference/bandage_walk_rows.md),
no row is a reference: each is measured along itself, which suits a set
of circles or other molecules that share blocks in many orders.

## Usage

``` r
bandage_synteny_rows(
  gfa,
  walks = NULL,
  blocks = NULL,
  genes = NULL,
  ribbons = NULL,
  joins = NULL,
  overlap = 30
)
```

## Arguments

- gfa:

  path or URL of a GFA file, plain or gzipped; of a gfa-to-tabix index
  (the `.graph.json` manifest, a format 2 `.graph.bed.gz` file, a format
  1 `.segs.bed.gz` file, or a local prefix of either); or of a
  gfa-to-tabix `--walks` file (`.walks.gz`, with its `.walks.gz.idx`
  directory beside it). An index or walk file needs `region`. The spec's
  `data.url`

- walks:

  the walks to draw, top to bottom, by name; every walk of the GFA in
  file order when `NULL`

- blocks:

  the blocks along each walk: a BED file or data frame of `walk`,
  `start`, `end` and `name`, bp from the walk's first base, a block read
  backwards named with a leading `-` or stranded `-`. Each step of the
  walk is a block named for its node when `NULL`

- genes:

  a gene file of the walks, BED, GFF3 or GTF as
  [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  reads it, each feature on the walk its sequence names. A feature named
  for its gene alone, as `coxI`, is the whole gene, bracketed above its
  row and named; one named for its gene and more, as `coxI 5' part`, is
  a piece of that gene. Each block takes the class of the features it
  shares `overlap` bp or more with: `coxI whole` where it helps build
  the whole gene, else `piece of coxI` where it holds a piece, else
  `no gene`

- ribbons:

  the ribbons to draw in place of those the walks' steps give: a TSV
  file or data frame of `upper`, `lower`, `node`, `upper_start`,
  `upper_end`, `lower_start`, `lower_end` and `reading`, `same` or
  `opposite`. From the steps, each step of a row joins the first step of
  the row below on the same node not joined yet, so each pass pairs once

- joins:

  places to mark on a row with a dashed line and a label, as where two
  molecules were joined: a data frame of `walk`, `at`, bp from the
  walk's first base, and `label`

- overlap:

  the bp a block and a feature share for the block to take the feature's
  class, or all of whichever is shorter than that

## Value

a `bandage_synteny_rows`: `rows`, a row per walk, top first, with its
`row` number, `label`, the walk's name, which
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
writes beside the row and may be changed, and `bp`; `blocks`, a row per
block with `walk`, `row`, `start`, `end`, `name`, `reversed`, `gene`,
`whole` and `class`, a factor of the whole genes, the pieces of genes
and `no gene`; `genes`, the whole genes on each row, `walk`, `row`,
`start`, `end` and `name`; `ribbons`, as `ribbons` takes them, with
`upper_row`; and `joins`, with `row`

## Examples

``` r
circles <- system.file("extdata", "three-circles.gfa", package = "ggbandage")
genes <- system.file("extdata", "three-circles-genes.bed", package = "ggbandage")
rows <- bandage_synteny_rows(circles, genes = genes)
autoplot(rows)
```
