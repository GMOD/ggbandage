# Each walk as a bar on its own bp

The reference walk on the top row and every other walk below it, each a
bar of the sequence it carries between the reference nodes flanking the
region. A repeat expansion reads as bar length, which no node layout
shows. On a walk file, a haplotype with no step on the reference across
the window draws as a stepless row under the reference's bar, its
readout stating the stretch of reference between its departure's ends
and its own bp there, and no line beside its bar.

## Usage

``` r
bandage_walk_rows(
  gfa,
  region = NULL,
  haplotypes = NULL,
  unabridged = "auto",
  context = NULL,
  reference = NULL,
  sort = c("length", "shared"),
  join = NULL,
  genes = NULL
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

- region:

  a 1-based locus, as a genome browser writes it, such as
  `"GRCh38#0#chr6:31,000,001-31,100,000"`, `"chr6:31000001..31100000"`
  or one base, `"chr6:31,000,001"`. On an index or walk file, the part
  of the graph under it, fetched by range request; on a GFA, the region
  the core crops to. The spec's `data.region`, which core reads 0-based

- haplotypes:

  the walks to draw under the reference, by sample or
  `sample#haplotype`, every one when `NULL`: the spec's `rows.kept`. On
  a walk file, also the walks to cut, its `data.haplotypes`

- unabridged:

  on a walk file, the haplotypes to read in full. Where haplotypes carry
  long extra sequence, such as a repeat array, a region can be too large
  to read whole: a cut reads as many haplotypes in full as it can and
  draws the rest of that sequence as hollow marks that show only its
  length.

  - `"auto"`, the default, reads as many as fit

  - a character vector reads the haplotypes it names for certain, each
    by sample (`"HG002"`), haplotype (`"HG002#1"`) or full walk name
    (`"HG002#1#chr6"`), then as many of the others as fit

  - `list(only = )` such a vector reads the haplotypes it names for
    certain and no others, as `list(only = "HG002#1")`

  - `TRUE`, or a lone `"all"`, reads every one for certain, which can be
    slow over a dense region

  - `FALSE`, or a lone `"none"`, reads none

  A message lists the haplotypes `"auto"` or a character vector left
  length only. Nothing is said where every one was read, or with `FALSE`
  or `list(only = )`, which ask for that. A haplotype read for certain
  that is too large to read, or whose sequence could not be read, is an
  error, and so is a name that matches no haplotype of the cut, such as
  a misspelt sample. The strings `"true"` and `"false"` are refused, and
  among several names `"auto"`, `"all"` and `"none"` are names. The
  spec's `data.unabridged`, which holds `"all"`, `"none"`, a list of
  names or `list(only = )` a list of names

- context:

  on a walk file, bp of reference kept past each end of `region`; `NULL`
  keeps what the browser readers keep, gfa-tabix's `WALK_CONTEXT`. The
  spec's `data.context`

- reference:

  the reference walk, when it is not the one rank-0 segments name or the
  first: the spec's `data.reference`. A walk file and an rGFA are stored
  along one reference, so naming another, or a walk the graph lacks,
  warns and draws the rows against the graph's own

- sort:

  `"length"` puts the longest first; `"shared"`, the spec's `rows.sort`,
  puts each row under the one it shares the most graph nodes with, a
  layout aid that says nothing about relatedness

- join:

  bp of unshared sequence a ribbon runs across; `NULL` for 1/2000 of the
  longest bar

- genes:

  a gene file of the reference, as
  [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  takes it.
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  boxes each gene on the reference's row and names it. The file has the
  reference's genes alone, so no other row gets a box

## Value

a `bandage_walk_rows`: `rows`, a row per walk with its `label`, `bp`,
`line`, the one line
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
writes beside its bar: the bp the bar shows, after a greater-or-equal
sign where its contig runs on, its change against the reference where it
crosses the whole window, and `// N kb` for the bp its breaks stand for;
`readout`, everything bandage-core says of the row, which a browser
gives on hover; `linked`, `FALSE` for a walk measured from one flank,
which gets no ribbons or letters, `stepless`, `TRUE` for a haplotype
with no step on the reference across the window, whose `offReferenceBp`
is its own bp between its departure's ends, and `placementChoice`,
`TRUE` where an end of one of its departures lies on a node the
reference passes more than once, so which pass it takes was the walk
file writer's choice; `runs`, a row per stretch of a bar, `xmin` and
`xmax` in bp along the row, with `kind` and, on the reference's path,
`referenceStart` and `reversed`, `TRUE` where its steps run against the
reference's strand, and on a gap, the `cause` a walk-file cut states:
`missing`, `away`, `own`, `mixed`, `unread` or `departure`, else
`outside`, and `heldBp`, the bp a stretch away from the window holds
where it is drawn shorter; `causes`, the words bandage-core gives each
cause, which a gap's `kind` takes. Each row reads its walk's contig as
it is stored. A stretch of a haplotype the cut did not read in full,
which has its length alone, has the `kind` `abridged`, a level that
stays whatever words the key gives it:
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
labels it with the object's `abridged$label`,
`length only: sequence not read`, over `abridged$count`, such as
`3 of 90 haplotypes`, and writes `abridged$marks`' `text`, such as
`106 kb · length only`, inside each mark with room for it, shrunk to fit
down to 5.5 pt, or its `short`, `106 kb`, where only that fits. Its row,
which ribbons and blocks leave out, ends its line and readout
`not compared`, and `unabridged` reads such a haplotype in full; and
`links`, a row per ribbon from row `row` to the next, `a0`/`a1` along
the upper bar and `b0`/`b1` along the lower, `b0 > b1` where the lower
walks it backwards; and `blocks`, a row per stretch of a block of nodes
off the reference's path that two or more rows walk, `letter` A for the
block with the most bp over every visit. A block counts once a stretch
of it reaches 1.2% of the longest bar, wide enough to draw and letter.
Which rows are drawn decides the blocks: another row can split one. With
`genes`, also `genes`, a row per gene on the reference's row, `xmin` and
`xmax` in bp along the row and `label`, its name, `NA` for one
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
boxes without a name, as an accession beside a gene symbol.
