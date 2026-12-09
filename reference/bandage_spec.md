# A plot written back as a graph spec

The spec of the plot's layout, as
[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
stated it, with what the plot changes: a field mapped with `aes()` on
[`geom_bandage_nodes()`](https://gmod.org/ggbandage/reference/geom_bandage_nodes.md)
or
[`geom_bandage_edges()`](https://gmod.org/ggbandage/reference/geom_bandage_edges.md)
becomes the channel's `field`, `colour` the `color`, `linewidth` the
`strokeWidth` and `alpha` the `opacity`, and the scale `+` gives that
aesthetic becomes the channel's `scale`: a `scale_*_bandage_*()` scale
its scheme, type and limits; another continuous scale its colours or
widths at the ends as `range`, and its limits as the domain; a discrete
one its limits as an ordinal `domain` and their colours as `range`. A
colour mapped on the lanes, a layer of `lanes = TRUE` as
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
draws where `resolve.scale.color` is `shared`, becomes each lifted
walk's `walks[].encoding.color`, a lane field (`progress`, `position`,
`pass`, ...) and the colour scale; lanes drawn in core's colours through
[`I()`](https://rdrr.io/r/base/AsIs.html) leave the walks' encodings as
the spec states them. A facet's `ncol` becomes the facet's `columns`.
What
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
drew from the spec and the plot leaves alone stays as the spec states
it. Core reads the result, so a field the grammar has no column for is
refused with the reason. The list is JSON-able as panbandage, JBrowse's
graph plugin and `bandage-figure` read it:
`jsonlite::toJSON(bandage_spec(p), auto_unbox = TRUE)`. A channel turned
off, the spec's `null`, is `NA` in the list, as
[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
takes it.

## Usage

``` r
bandage_spec(plot)
```

## Arguments

- plot:

  a ggplot of a `bandage_layout`, as
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  or `ggplot(<bandage_layout>)` makes

## Value

the graph spec, a list
