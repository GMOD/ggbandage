# Graph nodes as thick paths

By default each node takes the colour, opacity and width bandage-core
gives it, through [`I()`](https://rdrr.io/r/base/AsIs.html). Map
`colour`, `alpha` or `linewidth` to a field of the node table, a column
named as the graph spec names it (`node`, `order`, `depth`,
`haplotypes`, `length`, `rank`, `position`, `frequency`), and give a
scale, such as
[`scale_colour_bandage_rainbow()`](https://gmod.org/ggbandage/reference/scale_colour_bandage.md)
or
[`scale_linewidth_bandage()`](https://gmod.org/ggbandage/reference/scale_linewidth_bandage.md),
to draw it your own way;
[`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
writes the mapping back as the spec's `nodes.encoding`. `depth` counts
the passes the walks make through the node, and `haplotypes` the
haplotypes that pass it, each once however often it passes. `frequency`
is the share of the graph's haplotypes that pass the node, `haplotypes`
over all of them, never above 1, or the node's `AF` tag or its entry in
`frequencies` as given, and `NA` with none of the three. `position` is
the reference bp at the node's middle, or at the middle of the piece of
it a stroke draws where the position ramp paints it in pieces, and `NA`
off the reference. A row a lift fades, or whose `alpha` is under 1, is
drawn opaque in its colour mixed with `background` after scales map it,
so a mapped colour fades too and strokes that overlap do not darken. It
hides what is under it.

## Usage

``` r
geom_bandage_nodes(
  mapping = NULL,
  data = NULL,
  background = "white",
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

- lifted:

  `FALSE` for only the rows a lift fades, which the Bandage view paints
  as one layer under everything else, `TRUE` for only the rest, `NULL`
  for all

- encoded:

  `TRUE` for only the strokes the spec's node encoding paints, `FALSE`
  for only those drawn in core's own inks: a lifted walk's lanes, a
  placeholder for sequence not read, a collapsed site's band, a path's
  stripe and a run through folded sites, `NULL` for all. The `mark`
  column names which each row is

- lanes:

  `TRUE` for only a lifted walk's lanes, whose `walk`, `lane`, `pass`,
  `slot`, `progress` and `position` columns a lane's colour maps,
  `FALSE` for only the rest, `NULL` for all

- ...:

  passed to
  [`ggplot2::layer()`](https://ggplot2.tidyverse.org/reference/layer.html)
  params
