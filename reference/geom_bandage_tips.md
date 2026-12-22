# Tips at the ends of lines that continue outside the region

A small open arrow tip in the line's colour, its apex on the line's tip,
drawn where the loaded data shows the line's sequence goes on: a
haplotype that leaves or rejoins the reference outside the region, or
the reference itself. A faded tip is stroked opaque in its colour mixed
with the background, as the faded nodes are. `ends = list(show = FALSE)`
in
[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
leaves the layout's `tips` table empty.

## Usage

``` r
geom_bandage_tips(
  mapping = NULL,
  data = NULL,
  background = "white",
  lifted = NULL,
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

- ...:

  passed to
  [`ggplot2::layer()`](https://ggplot2.tidyverse.org/reference/layer.html)
  params
