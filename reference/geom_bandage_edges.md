# Graph edges as their Bezier curves

A link that skips reference sequence, an arch of round dots or short, or
that reads one reference node as the reference does and the next against
it, is the only mark of what it joins, and a plain link whose ends the
layout lays apart along the nodes would be hidden under them, so draw
these over the nodes they meet: plain links with `over_nodes = FALSE`
before
[`geom_bandage_nodes()`](https://gmod.org/ggbandage/reference/geom_bandage_nodes.md),
and these with `over_nodes = TRUE` after it, as
[autoplot()](https://gmod.org/ggbandage/reference/autoplot.bandage_layout.md)
and the Bandage view do. Map `colour`, `alpha` or `linewidth` to a link
field, `from`, `to`, `depth`, `haplotypes` or `skipped`, to draw the
links your own way.

## Usage

``` r
geom_bandage_edges(
  mapping = NULL,
  data = NULL,
  background = "white",
  over_nodes = NULL,
  lifted = NULL,
  encoded = NULL,
  lanes = NULL,
  ...
)
```

## Arguments

- mapping:

  aesthetics that override the defaults

- data:

  a `bandage_layout`, or `NULL` for the plot's

- background:

  what faded and see-through ink is mixed with, the plot's background

- over_nodes:

  `TRUE` for only the links the Bandage view paints over the nodes,
  those whose rows have `deletion`, `turn` or `along`, `FALSE` for only
  the rest, `NULL` for all

- lifted:

  `FALSE` for only the rows a lift fades, which the Bandage view paints
  as one layer under everything else, `TRUE` for only the rest, `NULL`
  for all

- encoded:

  `TRUE` for only the links the spec's link encoding paints, `FALSE` for
  only those drawn in core's own inks: a lifted walk's lanes, the
  deletions and the links of a run through folded sites, `NULL` for all.
  The `mark` column names which each row is

- lanes:

  `TRUE` for only a lifted walk's lanes, whose `walk`, `lane`, `pass`,
  `slot`, `progress` and `position` columns a lane's colour maps,
  `FALSE` for only the rest, `NULL` for all

- ...:

  passed to
  [`ggplot2::layer()`](https://ggplot2.tidyverse.org/reference/layer.html)
  params
