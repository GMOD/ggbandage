# Bubble halos, where the Bandage view draws them

Under `bubbles = list(show = TRUE)`, a wide pale stroke along every node
inside each bubble, the nodes between the two the bubble hangs from,
which
[`geom_bandage_labels()`](https://gmod.org/ggbandage/reference/geom_bandage_labels.md)
names. bandage-core lays its halos over the graph at an opacity of 0.22,
which tints the nodes under them; this draws them in that colour mixed
with `background`, so add it before the nodes and links, as
[autoplot()](https://gmod.org/ggbandage/reference/autoplot.bandage_layout.md)
does, and they keep their own colours. A bubble under 50 bp has a tick
in place of a halo, and a bubble that is the whole drawing has neither.

## Usage

``` r
geom_bandage_halos(data = NULL, background = "white")
```

## Arguments

- data:

  a `bandage_layout`, or `NULL` for the plot's

- background:

  what faded and see-through ink is mixed with, the plot's background
