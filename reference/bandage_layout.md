# Lay out a GFA graph with the Bandage engine

Builds a graph spec in bandage-core's grammar from the arguments, the
spec panbandage, JBrowse's graph plugin and `bandage-figure` read too,
and lays the graph out and draws it as tables. The R arguments build the
spec's `data`, `layout`, `walks`, `facet`, `genes`, `width` and
`height`; `...` takes any other part of it, spelled as the grammar
spells it, so
`nodes = list(encoding = list(color = list(field = "depth")))` colours
the nodes by depth. Core refuses a key the grammar does not have, naming
the keys its part takes. A key the grammar has and the drawing is made
without is a warning that names the key and says why: another layout
mode's, as `layout = list(mode = "anchored", engine = "stress")`; one
whose own part is off, as `facet = "walk"` with one walk lifted; or a
name that matches nothing in the graph, as a walk no walk has. What the
graph decides for a key left unset is not said. The layout keeps the
spec as stated, which
[`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
writes back, and the spec as resolved on the graph, every default filled
and each domain measured, as `meta$spec`, which
[autoplot()](https://gmod.org/ggbandage/reference/autoplot.bandage_layout.md)
maps with `aes()` and scales.

## Usage

``` r
bandage_layout(
  gfa,
  layout = "force",
  walks = NULL,
  facet = NULL,
  ncol = NULL,
  width = 1000,
  height = NULL,
  region = NULL,
  genes = NULL,
  haplotypes = NULL,
  unabridged = "auto",
  context = NULL,
  frequencies = NULL,
  haplotype_genes = NULL,
  ...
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

- layout:

  the spec's `layout`: a mode, `"force"`, `"anchored"`, `"ordered"` or
  `"samplerows"`, or the whole object, as
  `list(mode = "force", engine = "stress", spread = "compress")`

- walks:

  the spec's `walks`, the walks (P/W lines) to lift out of the drawing:
  names, each in full or a prefix such as `"HG00097#1"` or `"HG00097"`,
  which lifts every walk it begins, or a list of the grammar's walk
  entries, as
  `list(name = "HG01106#1", encoding = list(color = list(field = "pass")))`.
  Walks lifted together share one panel, one flat colour each, side by
  side where they share nodes; once one of them passes a node twice,
  each draws a thread per pass. A walk's `color` field is `"walk"` for
  one flat colour, `"progress"` to shade it start to end, or `"pass"` to
  colour each trip it makes round nodes it steps again, with
  `scale = list(scheme = )` naming the colour family. Its `passes`, a
  data frame, names the passes core finds by `pass`, counted from 0 as
  the lane rows' `pass` column counts them, with a `name` each, or
  states them by `start` and `end` in bp from the walk's first base, for
  a walk that steps no node twice.
  [`bandage_pass_bar()`](https://gmod.org/ggbandage/reference/bandage_pass_bar.md)
  draws the passes along the walk

- facet:

  the spec's `facet`: `"walk"` for a panel per lifted walk, or
  `list(field = "walk", columns = 2)`

- ncol:

  panels across, the facet's `columns`

- width, height:

  the size in px, 1/96 in, of the pane the drawing is fit to and its
  labels placed in, as a browser's canvas. The layout's `pane` is that
  pane in the drawing's units, `x` and `y` limits, which
  [autoplot()](https://gmod.org/ggbandage/reference/autoplot.bandage_layout.md)
  draws as the panel. Give the size the panel is drawn at: a node's
  length and a gene's name are written in 10 and 11 px text, which only
  at that size stand where bandage-core left room for them. In a graph
  with no reference, `width` decides which links have room for an
  arrowhead. On a graph with a reference, the force layout shapes only
  what is large enough at that size and hangs each smaller variant on
  the reference, so a new size can change the drawing's shape. Under
  `layout = list(engine = "stress")` the layout keeps what lies beside
  the reference clear of it at `width` by `height`, and a compressing
  `spread` sizes its shortest nodes for `width`. With no `height`, the
  pane is as tall as the drawing needs at `width`, from 160 px to 800,
  as `bandage-figure` sizes it: a row layout's rows (`"anchored"`,
  `"samplerows"` or `"ordered"`), which core lays a fixed px apart, or
  another layout's own shape. A faceted layout's panes are 800 px tall

- region:

  a 1-based locus, as a genome browser writes it, such as
  `"GRCh38#0#chr6:31,000,001-31,100,000"`, `"chr6:31000001..31100000"`
  or one base, `"chr6:31,000,001"`. On an index or walk file, the part
  of the graph under it, fetched by range request; on a GFA, the region
  the core crops to. The spec's `data.region`, which core reads 0-based

- genes:

  the spec's `genes`: path or URL of a GFF3, GTF or BED file of genes on
  the reference, plain, gzipped, or bgzipped with a `.tbi` or `.csi`
  index beside it, to pin on the backbone; or the part whole, as
  `list(data = list(url = , contigs = c(chr6 = "NC_000006.12"), names = c("C4A", "C4B")))`,
  whose `contigs` give the name the file gives each backbone contig it
  names otherwise (a name differing only by a `chr` prefix needs none)
  and whose `names` keep only those genes.
  [`geom_bandage_genes()`](https://gmod.org/ggbandage/reference/geom_bandage_genes.md)
  draws them, and
  [`vignette("genes")`](https://gmod.org/ggbandage/articles/genes.md)
  has a worked example

- haplotypes:

  on a walk file, the `sample#haplotype` walks to cut, every one when
  `NULL`. The spec's `data.haplotypes`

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

- frequencies:

  each node's frequency, as a data frame of `name` and `frequency` such
  as
  [`vcf_frequencies()`](https://gmod.org/ggbandage/reference/vcf_frequencies.md)
  returns, or a numeric vector named by node. Each stands as given,
  above 1 too, in place of the node's `AF` tag and of the share of the
  graph's haplotypes that pass it, which the walks give; a node given
  `NA` is as one not named. The spec's `data.frequencies`, which the
  `frequency` field reads

- haplotype_genes:

  genes on the haplotypes' own contigs, for sequence the reference's
  file does not reach, such as a further copy of a gene: path or URL of
  a GFF3, GTF or BED file, or a data frame with columns `contig`,
  `start` and `end` (0-based, half-open) and `name`. A contig is named
  as in the walk, `"HG01978#2#CM089273.1"`, or `"CM089273.1"` where no
  other haplotype has a contig of that name. Each gene is outlined and
  named on the nodes its haplotype walks off the reference; one that
  lies mostly on the reference's nodes is left to `genes`, and a message
  names it. The spec's `genes.data.names` keeps genes of both files

- ...:

  other parts of the spec, such as `nodes`, `links`, `deletions`,
  `sites`, `ends`, `labels` and `legend`, and `data`, whose keys join
  the ones the arguments state: `data = list(links = "between")` draws,
  on a walk file, the links taken by any haplotype between the nodes
  shown, not only by those shown, and `data = list(reference = "R")`
  names the reference walk, which genes are pinned on.
  `layout = list(mode = "force", along = "R")` lays the graph out along
  walk R whatever the reference, so layouts that differ only in their
  reference or genes share one map. `data = list(nodes = list(url = ))`
  names a node table, a TSV whose header starts `node` with a row per
  node by its segment name, or `data = list(nodes = <data frame>)` gives
  one; each other column becomes a node field, which
  `labels = list(nodes = list(field = "label"))` writes on each node and
  `nodes = list(encoding = list(color = list(field = )))` may colour by.
  `sites = list(small = list(show = TRUE))` draws every site at any
  size, and `ends = list(show = FALSE)` draws no tip where a line
  continues outside the region

## Value

a `bandage_layout`: tables of the drawing, a row per point of each
stroke, with the grammar's fields as columns (nodes: `node`, `order`,
`depth`, `haplotypes`, `length`, `rank`, `position` with its `start` and
`end`, `frequency`, `lifted`, and `walk`, `sample` and `haplotype`,
those of the walks stepping on the node where they all have one, though
under a lift `walk` is a lane's walk; links: `from`, `to`, `depth`,
`haplotypes`, `skipped`, `lifted`; lanes: `walk`, `lane`, `pass`,
`slot`, `progress`, `position`) beside the resolved `color`, `alpha` and
`width`, and a `mark` naming what paints the row. Under
`paths = list(show = TRUE)` a stripe's row has its `path`, the path's
name as the key writes it, and `path_key` has each striped path's
`name`, that `path` and its `color`, which
[autoplot()](https://gmod.org/ggbandage/reference/autoplot.bandage_layout.md)'s
key lists. Under `bubbles = list(show = TRUE)`, `halos` has a row per
point of each node inside a bubble, a `stroke` per node, and
`halo_ticks` the foot of the tick over each bubble under 50 bp, which
[`geom_bandage_halos()`](https://gmod.org/ggbandage/reference/geom_bandage_halos.md)
and
[`geom_bandage_labels()`](https://gmod.org/ggbandage/reference/geom_bandage_labels.md)
draw
