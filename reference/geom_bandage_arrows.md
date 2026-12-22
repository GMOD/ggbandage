# Strand arrowheads, a fixed size at any zoom

A head wider than its lane stands on a white halo, as the Bandage view
draws it, where the layout's `arrows` table marks it `halo`. A faded
head is filled opaque in its colour mixed with the background, as the
faded nodes and links are.

## Usage

``` r
geom_bandage_arrows(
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
