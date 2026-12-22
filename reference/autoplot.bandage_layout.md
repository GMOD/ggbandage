# The graph as the Bandage view draws it

The layout's spec, as core resolved it on the graph, drawn as ggplot2
layers: the node colour and width, and the link width where it shares
the nodes' scale, each with a field, become an `aes()` mapping of that
field's column and the `scale_*_bandage_*()` scale that paints it, over
the domain core measured, so `+` another scale redraws the graph in it
and
[`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
writes the plot back as a spec. Other channels keep core's colours,
opacities and widths through [`I()`](https://rdrr.io/r/base/AsIs.html).
Where `resolve.scale.color` keeps colours independent, the default, a
lifted walk's lanes take core's colours through
[`I()`](https://rdrr.io/r/base/AsIs.html); where it is `shared` and
every lifted walk takes one channel by `progress` or `position`, the
lanes map it with `aes()` too. Placeholders, collapsed sites and runs
through folded sites keep core's colours; under a lift the lanes carry
every colour and the rest fades in grey, so the node colour is not
mapped. The layout's pane is the panel, so a plot whose panel is drawn
at the spec's `width` by `height` draws the graph, its text and the room
bandage-core left for the text at one scale, as a browser's canvas does.
A row layout (`"anchored"`, `"samplerows"` or `"ordered"`) keeps its
rows the px apart core lays them, in the middle of the pane, so give it
the `height` its rows need. A bubble's halo, under
`bubbles = list(show = TRUE)`, lies under everything. Plain links lie
under the nodes, and over them links that skip reference sequence or
turn strand against it, and plain links the nodes would hide, their ends
laid apart along them, so none is hidden under the nodes it meets. Under
a lift, what it fades is drawn first, as one layer under the rest, mixed
with the background after scales. Faceted by the spec's `facet`, its
`columns` across. The graph's key, as bandage-core writes it, is at the
top; an entry a scale stands for leaves it once `+` replaces that scale,
and the new scale's guide names it. The key wraps in the width the plot
is drawn in, so plots side by side in a patchwork or a grid keep their
keys apart. In a patchwork, a plot with a key fills its cell and keeps
its key where `guides = "collect"` gathers the others'; one without,
under `guides(bandage_keys = "none")`, lines its panel up with its
neighbours'.

## Usage

``` r
# S3 method for class 'bandage_layout'
autoplot(object, ...)
```

## Arguments

- object:

  a `bandage_layout`

- ...:

  unused
