# Line widths as bandage-core draws them

Each value's width in px from core's own width scale over the scale's
limits, drawn at px / `.pt`: proportional from zero, so the domain's top
is drawn at the range's top and nothing thinner than the range's bottom
but a zero, which is a hairline beneath it. A `"log"` width runs between
the range's ends.
[autoplot()](https://gmod.org/ggbandage/reference/autoplot.bandage_layout.md)
adds the one the spec's node width states, with a guide only where the
graph's key has no thickness entries;
[`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
writes it back as the channel's scale.

## Usage

``` r
scale_linewidth_bandage(
  name = ggplot2::waiver(),
  range = c(1, 6),
  limits = NULL,
  type = c("linear", "log", "sqrt"),
  guide = "legend",
  ...
)
```

## Arguments

- name:

  the scale's title

- range:

  the widths in px, 1/96 in, at the domain's ends

- limits:

  the domain, `domainMin` and `domainMax`, the data's range when `NULL`

- type:

  `"linear"`, `"log"` or `"sqrt"`, how core spreads the scheme over the
  domain

- guide:

  a guide, a legend by default

- ...:

  passed to
  [`ggplot2::continuous_scale()`](https://ggplot2.tidyverse.org/reference/continuous_scale.html),
  or
  [`ggplot2::discrete_scale()`](https://ggplot2.tidyverse.org/reference/discrete_scale.html)
  for `random`
