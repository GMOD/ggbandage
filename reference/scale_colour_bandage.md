# Colour scales in bandage-core's schemes

A ggplot2 scale that paints each value as bandage-core does: the colour
comes from core's own scale in the bundle, over the scale's limits, so a
graph drawn in R takes the colours BandageJS and JBrowse give it.
`scale_colour_bandage_*()` and `scale_fill_bandage_*()` name a scheme
each, as the graph spec's `scale.scheme` does: `rainbow`, the reference
ramp red to magenta that `position` takes; `wheel`, Bandage's whole hue
circle that `order` takes; `random`, a hue hashed from each value,
stable across cuts, for `node`; `rank`, rank 0 blue and then a gradient;
`depth` and `length`, a gradient each; and the walk families `grey`,
`blue`, `red`, `purple`, `green` and `orange`.
[autoplot()](https://gmod.github.io/ggbandage/reference/autoplot.bandage_layout.md)
adds the one the spec's node colour names, over the domain core
measured, with no guide, since the graph's key names it;
[`bandage_spec()`](https://gmod.github.io/ggbandage/reference/bandage_spec.md)
writes it back as the channel's scale.

## Usage

``` r
scale_colour_bandage(
  scheme,
  name = ggplot2::waiver(),
  limits = NULL,
  type = c("linear", "log", "sqrt"),
  na.value = NA,
  guide = NULL,
  aesthetics = "colour",
  ...
)

scale_fill_bandage(scheme, ..., aesthetics = "fill")

scale_colour_bandage_rainbow(...)

scale_colour_bandage_wheel(...)

scale_colour_bandage_random(...)

scale_colour_bandage_rank(...)

scale_colour_bandage_depth(...)

scale_colour_bandage_length(...)

scale_colour_bandage_grey(...)

scale_colour_bandage_blue(...)

scale_colour_bandage_red(...)

scale_colour_bandage_purple(...)

scale_colour_bandage_green(...)

scale_colour_bandage_orange(...)

scale_fill_bandage_rainbow(...)

scale_fill_bandage_wheel(...)

scale_fill_bandage_random(...)

scale_fill_bandage_rank(...)

scale_fill_bandage_depth(...)

scale_fill_bandage_length(...)

scale_fill_bandage_grey(...)

scale_fill_bandage_blue(...)

scale_fill_bandage_red(...)

scale_fill_bandage_purple(...)

scale_fill_bandage_green(...)

scale_fill_bandage_orange(...)
```

## Arguments

- scheme:

  one of
  [`bandage_schemes()`](https://gmod.github.io/ggbandage/reference/bandage_schemes.md)

- name:

  the scale's title

- limits:

  the domain, `domainMin` and `domainMax`, the data's range when `NULL`

- type:

  `"linear"`, `"log"` or `"sqrt"`, how core spreads the scheme over the
  domain

- na.value:

  the colour of a missing value, the scale's `invalid`, core's grey when
  `NA`

- guide:

  a guide, a colourbar unless the scheme is `random`

- aesthetics:

  the aesthetics the scale serves

- ...:

  passed to
  [`ggplot2::continuous_scale()`](https://ggplot2.tidyverse.org/reference/continuous_scale.html),
  or
  [`ggplot2::discrete_scale()`](https://ggplot2.tidyverse.org/reference/discrete_scale.html)
  for `random`
