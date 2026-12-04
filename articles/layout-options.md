# Layout options

[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
builds a graph spec in bandage-core’s grammar, the spec BandageJS,
JBrowse’s graph plugin and `bandage-figure` read too. Its arguments
build the spec’s `data`, `layout`, `walks`, `facet`, `genes`, `width`
and `height`; `...` takes any other part, spelled as the grammar spells
it.
[`?bandage_layout`](https://gmod.org/ggbandage/reference/bandage_layout.md)
lists every argument, and bandage-core’s [GraphSpec
reference](https://github.com/GMOD/bandage-core/blob/main/docs/spec.md)
lists every key of the spec with its default.

Core refuses a key the grammar does not have and names the keys it
takes, so a misspelt or flat key such as `nodeWidth = "uniform"` stops
with `nodeWidth is no key here` and the spec’s parts. The layout keeps
the spec as stated, and the spec as resolved on the graph, every default
filled and each domain measured, as `$meta$spec`.

| Argument | Effect |
|----|----|
| `walks = c("GRCh38", "HG00097#1")` | Haplotypes to colour, each named in full or by a prefix |
| `walks = list(list(name = "HG01106#1", encoding = list(color = list(field = "pass"))))` | A walk coloured by pass: each trip it makes round nodes it steps again takes its own colour. `passes = data.frame(pass = 0:1, name = c("first", "second"))` names them, counted from 0. Its walk row under `hues = "walk"` takes the same colours, and [`bandage_pass_bar()`](https://gmod.org/ggbandage/reference/bandage_pass_bar.md) draws the passes along the walk alone |
| `facet = "walk", ncol = 2` | One panel per walk, two across |
| `layout = list(engine = "stress")` | Reference drawn straight, variants hanging off it. Default is Bandage’s force-directed layout |
| `layout = list(spread = "compress")` | Long and short nodes drawn nearer the mean length, so one long insertion doesn’t fill the figure. Default draws length proportional to bp |
| `genes` | A GFF3 or BED file pinned onto the reference, or `list(data = list(url = , names = c("C4A", "C4B")))` to name only some |
| `width = 840, height = 400` | The size, in px of 1/96 in, of the panel the graph is drawn in. bandage-core places node lengths and gene names for that size, so give the size the panel comes out at: the gallery’s 9 by 5 in figures with the key on top have a panel of 840 by 400 px. Default: 1000 by 800 |
| `context = 30000` | On a walk file, 30 kb of reference past each end of `region`, so the drawing shows where straight reference meets the variation. Default: what the browser readers keep |
| `sites = list(small = list(show = TRUE))` | Every node drawn, however small at the figure’s size. Default leaves out sites drawn under 3 px long with the reference between where they attach, as the browser readers do at overview; the key’s last line counts them and the layout’s `sites` table lists them. Either way, with walks, a skip too short on screen to arch is drawn as its plain link and counted on that line |
| `nodes = list(encoding = list(color = list(field = "depth")))` | Nodes coloured by depth, in core’s `depth` scheme |
| `data = list(links = "between")` | On a walk file, the links any haplotype takes between the nodes shown, not only those the shown haplotypes walk |

## Writing a part in R

A part is a named [`list()`](https://rdrr.io/r/base/list.html), nested
as the spec nests it, so the spec’s
`{ "nodes": { "encoding": { "color": { "field": "depth" } } } }` is
`nodes = list(encoding = list(color = list(field = "depth")))`, passed
through `...`.

- The spec goes to core as JSON, and a vector of length one goes out as
  a single value, not an array. Where the grammar wants an array of one,
  such as a scale’s `range` of one colour or one gene’s `names`, write
  `list(x)` or `I(x)`. The arguments do this for the arrays they state:
  `haplotypes`, `walks`, a walk’s `passes`, and the genes’ `contigs` and
  `names`
- A data frame is a list of rows only where an argument says so, as
  `passes` and `frequencies` do

## Fields, aes() and scales

A channel’s `field` is a column of the layout’s tables: nodes have
`node`, `order`, `depth`, `length`, `rank`, `position` and `frequency`,
links `from`, `to`, `depth` and `skipped`, and a lifted walk’s lanes
`walk`, `lane`, `pass` and `slot`.
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
maps each channel of the spec with a field as `aes()` and adds the
`scale_*_bandage_*()` scale of core’s scheme, whose colours come from
core’s own scale, so the same field draws the same colours in R and in
BandageJS.

``` r

g <- bandage_layout(gfa)
autoplot(g)                                   # by position, scale_colour_bandage_rainbow()
autoplot(g) + scale_colour_viridis_c()        # the same field, another scale
ggplot(g) +
  geom_bandage_edges() +
  geom_bandage_nodes(aes(colour = depth, linewidth = depth)) +
  scale_colour_bandage_depth() +
  scale_linewidth_bandage(range = c(1, 9))    # widths in px
```

## Writing a plot back as a spec

[`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
writes a plot back as a spec, a list that
`jsonlite::toJSON(auto_unbox = TRUE)` turns into the JSON BandageJS and
JBrowse read:

- A field mapped with `aes()` on
  [`geom_bandage_nodes()`](https://gmod.org/ggbandage/reference/geom_bandage_nodes.md)
  or
  [`geom_bandage_edges()`](https://gmod.org/ggbandage/reference/geom_bandage_edges.md)
  becomes that part’s channel `field`: `colour` the `color` channel,
  `linewidth` `strokeWidth` and `alpha` `opacity`
- The scale `+` gives that aesthetic becomes the channel’s `scale`
- [`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
  refuses a mapping to an expression, such as `aes(colour = depth > 2)`,
  because no host can read it, so map a column
- A constant through [`I()`](https://rdrr.io/r/base/AsIs.html), such as
  `colour = I("red")`, states no channel, so the spec keeps what it
  stated. The layers draw core’s own colours, widths and alphas through
  [`I()`](https://rdrr.io/r/base/AsIs.html), which is why a lifted
  walk’s lanes keep core’s colours unless
  `resolve = list(scale = list(color = "shared"))` puts them on one
  scale by `progress` or `position`
