# Genes pinned on the backbone

Outlines each exon round the stretch of node that carries it, under the
nodes, on the nodes the drawing strokes, and names each gene where the
Bandage view places its name, with a leader to its pin. Needs a layout
made with `genes`; add it before
[`geom_bandage_nodes()`](https://gmod.github.io/ggbandage/reference/geom_bandage_nodes.md)
so the nodes draw over the outline. A gene whose row is dropped from the
layout's `genes` goes unnamed, and one dropped from its `exons`
unoutlined.

## Usage

``` r
geom_bandage_genes(data = NULL, outline = 3, colour = NULL, key = "exon")
```

## Arguments

- data:

  a `bandage_layout`, or `NULL` for the plot's

- outline:

  px the outline reaches past each side of the node

- colour:

  the outline's colour, the Bandage view's exon gold when `NULL`

- key:

  the legend entry naming the outline, or `NULL` for none

## Value

the outlines, the names' leaders and the names, and the outline's legend
entry
