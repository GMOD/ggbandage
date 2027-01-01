# Layout options

[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
builds a graph spec in bandage-core’s grammar. panbandage, JBrowse’s
graph plugin and `bandage-figure` read the same spec.

- The arguments build the spec’s `data`, `layout`, `walks`, `facet`,
  `genes`, `width` and `height`
- `...` takes any other part of the spec, under its name in the grammar
- [`?bandage_layout`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  lists every argument
- bandage-core’s [GraphSpec
  reference](https://github.com/GMOD/bandage-core/blob/main/docs/spec.md)
  lists every key of the spec with its default

bandage-core rejects a key that the grammar does not have, and its error
lists the keys it accepts. For example, `nodeWidth = "uniform"` fails
with `nodeWidth is no key here` and a list of the spec’s parts.

A key the grammar has and the drawing is made without is a warning,
which names the key and says why:

- another layout mode’s key, such as
  `layout = list(mode = "anchored", engine = "stress")`, since the
  anchored layout places the nodes itself
- a key whose own part is off, such as `facet = "walk"` with one walk
  lifted
- a name that matches nothing in the graph, such as a walk in `walks`
  that the graph does not have

The layout is drawn without the key, or with what the warning names in
its place. A default that the graph chose for a key you left unset is
not a warning.

The layout keeps the spec as you stated it in `$spec`, and the spec as
resolved on the graph, with every default filled in and each domain
measured, in `$meta$spec`.

| Argument | Effect |
|----|----|
| `walks = c("GRCh38", "HG00097#1")` | Colours these haplotypes, each named in full or by a prefix |
| `walks = list(list(name = "HG01106#1", encoding = list(color = list(field = "pass"))))` | Colours a walk by pass. Each time the walk goes round nodes it has already stepped on, that pass gets a separate colour. `passes = data.frame(pass = 0:1, name = c("first", "second"))` names the passes, counted from 0. [`bandage_pass_bar()`](https://gmod.org/ggbandage/reference/bandage_pass_bar.md) draws the passes along that walk |
| `facet = "walk", ncol = 2` | Draws one panel per walk, two across |
| `layout = list(engine = "fmmm")` | Draws the graph as Bandage does, with the reference free to bend. The default for a graph with a reference draws it straight, with variants hanging off it. A graph with no reference, or one whose reference passes a node twice, is drawn as Bandage does by default |
| `transform = list(list(type = "fold", threshold = "auto"))` | Folds the variants too small to see into the reference and draws thicker bars, as JBrowse’s graph track does. A crowded region such as AMY1 draws many times faster. The nodes are then those of the folded graph, so leave it off to count or measure nodes |
| `layout = list(spread = "compress")` | Draws long and short nodes nearer the mean length, so one long insertion doesn’t fill the figure. The default draws length proportional to bp |
| `genes` | Outlines exons and names genes from a GFF3, GTF or BED file of the reference. Use `list(data = list(url = , names = c("C4A", "C4B")))` to keep only those genes. See [Genes](https://gmod.org/ggbandage/articles/genes.md) |
| `width = 840, height = 400` | Sets the size of the panel the graph is drawn in, in px of 1/96 in. bandage-core lays out node lengths and gene names for that size, so give the size of the panel in the saved figure. In the gallery’s 9 by 5 in figures with the key on top, the panel is 840 by 400 px. The default is 1000 wide and as tall as the drawing needs at that width, from 160 to 800 |
| `context = 30000` | On a walk file, adds 30 kb of reference past each end of `region`, so the drawing shows where the straight reference meets the variation. The default is the amount the browser readers keep |
| `sites = list(small = list(show = TRUE))` | Draws every node, however small at the figure’s size. By default the layout leaves out a site drawn under 3 px long when reference lies between the points where it attaches, as the browser readers do at overview. The key’s last line counts these sites, and the layout’s `sites` table lists them. With walks, in either case, a skip too short on screen to draw as an arch is drawn as a plain link and counted on the key’s last line |
| `nodes = list(encoding = list(color = list(field = "depth")))` | Colours nodes by depth, in bandage-core’s `depth` scheme |
| `unabridged = TRUE` | On a walk file, reads every haplotype in full, which can be slow over a dense region. The default, `"auto"`, reads as many haplotypes in full as fit and draws the rest of their sequence off the reference as hollow marks that show only its length. `c("HG00097#1")` reads the haplotypes it names for certain and then as many of the others as fit, `list(only = "HG00097#1")` reads those it names and no others, and `FALSE` reads none in full |
| `data = list(links = "between")` | On a walk file, draws the links any haplotype takes between the nodes shown. By default the layout draws only the links that the shown haplotypes walk |

## Writing a part in R

Write a part as a named [`list()`](https://rdrr.io/r/base/list.html),
nested the way the spec nests it, and pass it through `...`. The spec’s
`{ "nodes": { "encoding": { "color": { "field": "depth" } } } }` becomes
`nodes = list(encoding = list(color = list(field = "depth")))`.

- ggbandage sends the spec as JSON, where a vector of length one becomes
  a single value. Where the grammar expects an array of one item, such
  as a scale’s `range` with one colour or `names` with one gene, write
  `list(x)` or `I(x)`
- `haplotypes`, `walks`, a walk’s `passes`, and the genes’ `contigs` and
  `names` already send arrays
- A data frame becomes a list of rows in the arguments that say so, such
  as `passes` and `frequencies`

## Fields, aes() and scales

A channel’s `field` names a column of one of the layout’s tables:

- nodes have `node`, `order`, `depth`, `haplotypes`, `length`, `rank`,
  `position` and `frequency`
- links have `from`, `to`, `depth`, `haplotypes` and `skipped`
- the lanes of a lifted walk have `walk`, `lane`, `pass` and `slot`

For each channel in the spec that has a field,
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
maps the field with
[`aes()`](https://ggplot2.tidyverse.org/reference/aes.html) and adds the
`scale_*_bandage_*()` scale for bandage-core’s scheme. The scale uses
bandage-core’s colours, so a field is drawn in the same colours in R and
in panbandage.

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
writes a plot back as a spec. The spec is an R list, and
`jsonlite::toJSON(auto_unbox = TRUE)` turns it into the JSON that
panbandage and JBrowse read.

- A field mapped with
  [`aes()`](https://ggplot2.tidyverse.org/reference/aes.html) on
  [`geom_bandage_nodes()`](https://gmod.org/ggbandage/reference/geom_bandage_nodes.md)
  or
  [`geom_bandage_edges()`](https://gmod.org/ggbandage/reference/geom_bandage_edges.md)
  becomes the `field` of a channel on that part. `colour` maps to the
  `color` channel, `linewidth` maps to `strokeWidth`, and `alpha` maps
  to `opacity`
- The scale added with `+` for that aesthetic becomes the channel’s
  `scale`
- [`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
  refuses a mapping to an expression, such as `aes(colour = depth > 2)`,
  because no host can read it. Map a column instead
- A constant set with [`I()`](https://rdrr.io/r/base/AsIs.html), such as
  `colour = I("red")`, adds no channel, and the spec keeps the channel
  it had
- The layers draw bandage-core’s colours, widths and alphas with
  [`I()`](https://rdrr.io/r/base/AsIs.html), so the lanes of a lifted
  walk keep bandage-core’s colours. To put the lanes on one scale by
  `progress` or `position`, set
  `resolve = list(scale = list(color = "shared"))`
