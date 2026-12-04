# Walk-row block letters, on the graph

Letters each block that
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
letters on walk rows at the block's node furthest from the middle of the
drawing, so block A in the rows can be found in the graph above them.
Add it to the plot of a
[`bandage_layout()`](https://gmod.github.io/ggbandage/reference/bandage_layout.md)
of the same graph. It finds a block's nodes on the first row that walks
the block.

## Usage

``` r
geom_bandage_blocks(rows, steps, size = 4)
```

## Arguments

- rows:

  a
  [`bandage_walk_rows()`](https://gmod.github.io/ggbandage/reference/bandage_walk_rows.md)
  result

- steps:

  [`bandage_walk_steps()`](https://gmod.github.io/ggbandage/reference/bandage_walk_steps.md)
  of the same graph, with the rows' haplotypes

- size:

  text size in mm
