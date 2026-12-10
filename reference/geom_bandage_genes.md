# Genes pinned on the backbone

Outlines each exon with a ring round the stretch of node that carries
it, clear of the node's ink and of the lifted lanes on it, as
bandage-core outlines it, on the nodes the drawing strokes, and names
each gene where the Bandage view places its name, with a leader to its
pin, on a pale backing with no frame, so gold marks exons alone. A gene
the drawing holds only part of is named `LPA (partly in view)`. Needs a
layout made with `genes`; add it after
[`geom_bandage_nodes()`](https://gmod.org/ggbandage/reference/geom_bandage_nodes.md),
since the ring is drawn over what lies under it. Each ring clears the
widths bandage-core draws, so a node a mapped `linewidth` draws wider
can reach past it. A gene whose row is dropped from the layout's `genes`
goes unnamed, and one dropped from its `exons` unoutlined.

## Usage

``` r
geom_bandage_genes(data = NULL, outline = NULL, colour = NULL, key = "exon")
```

## Arguments

- data:

  a `bandage_layout`, or `NULL` for the plot's

- outline:

  px width of the outline's line, bandage-core's when `NULL`; 0 draws
  none

- colour:

  the outline's colour, the Bandage view's exon gold when `NULL`

- key:

  the legend entry naming the outline, or `NULL` for none

## Value

the outlines, the names' leaders and the names, and the outline's legend
entry
