# Node lengths, node names and pass names, where the Bandage view writes them

Each placeholder's length, the bp of a stretch the cut did not read, and
every node's where node lengths are on (`nodeLengths` when the layout is
made, else bandage-core's default), on a pale backing at the place the
Bandage view gives it, with a leader to its loop where the label stands
off. Where the layout states `labels = list(nodes = list(field = ))`,
each node's value of that field, such as a name from the `nodes` table,
in bold on a white backing at the middle of the node, a quarter of the
way along it, or beside it on a leader where other labels hold every
spot along it. Where the layout states
`labels = list(loops = list(field = ))`, each loop writes the names of
the walks taking it before its length, along it or beside it on a
leader, in the colour the loop is drawn in where a node table column or
the walks give it one. A walk lifted by pass has each pass named in the
pass's colour beside one of its threads, with a leader in that colour to
a dot on the thread. Under `bubbles = list(show = TRUE)` each bubble's
name stands over its nodes on a white chip ringed in the halos' colour,
and a bubble under 50 bp, which has no halo, has a tick over it.
[autoplot()](https://gmod.org/ggbandage/reference/autoplot.bandage_layout.md)
adds it.

## Usage

``` r
geom_bandage_labels(data = NULL)
```

## Arguments

- data:

  a `bandage_layout`, or `NULL` for the plot's

## Value

the bubbles' ticks and names, the node names' leaders and the names, the
leaders and the labels of the lengths, the leaders and the names beside
loops, then the leaders, the dots and the names of the passes, eleven
layers
