# Each walk's steps, with the bp each covers

The walks (W and P lines) of the GFA that
[`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
returns, a row per step in walk order. A walk that passes a node more
than once has a row per pass, numbered from 0 in walk order across all
the lines that hold pieces of it, as
[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
numbers a lifted walk's threads, so a step joins to its thread on `name`
and `pass`. A step on a segment with no length, or with no S line,
covers 0 bp.

## Usage

``` r
bandage_walk_steps(
  gfa,
  region = NULL,
  haplotypes = NULL,
  unabridged = "auto",
  context = NULL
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

## Value

a data frame of `walk`, as `sample#haplotype#contig:start-end` for a W
line or the path's name for a P line; `step`, from 1 in each line;
`node`; `strand`, `"-"` where the step reads the node backwards; `pass`;
and `start` and `end`, bp from the line's first base
