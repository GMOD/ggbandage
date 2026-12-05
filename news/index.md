# Changelog

## ggbandage (development version)

- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md),
  [`bandage_walk_rows()`](https://gmod.org/ggbandage/reference/bandage_walk_rows.md),
  [`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
  and
  [`bandage_walk_steps()`](https://gmod.org/ggbandage/reference/bandage_walk_steps.md)
  take `unabridged`, the abridged walks of a walk file to read in full:
  `"auto"`, the default, reads every one where the cut then keeps to the
  browser readers’ budgets and none where it does not, `TRUE` every one,
  `FALSE` none, and a character vector those it names. It is the spec’s
  `data.unabridged`. A cut used to read every one, which `TRUE` still
  does, and a dense region could take very long
- A cut that leaves walks abridged says how many in a message
- Breaking: in
  [`bandage_walk_rows()`](https://gmod.org/ggbandage/reference/bandage_walk_rows.md)’s
  `runs`, a stretch with its length only has the `kind` `abridged`,
  where it had bandage-core’s label `nodes not shown`. The label, now
  `length only: sequence not read yet`, is the object’s
  `abridged$label`, which
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  writes in the key; the object’s `not_loaded` is `abridged`

## ggbandage 0.1.0

The first release.

- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  lays out a GFA file, or a region of a gfa-to-tabix walk file or node
  and link index, with bandage-core 21.0.0, and returns its nodes,
  edges, walks and labels as data frames.
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  draws them, and the `geom_bandage_*()` layers draw them one part at a
  time
- Name walks in `walks` to lift them out of the graph and
  `facet = "walk"` for a panel each. `layout` takes Bandage’s
  force-directed layout, the default, or one with the reference along x
- [`bandage_walk_rows()`](https://gmod.org/ggbandage/reference/bandage_walk_rows.md)
  gives each walk as a bar on its own bp, with the blocks of sequence
  several walks share,
  [`bandage_walk_steps()`](https://gmod.org/ggbandage/reference/bandage_walk_steps.md)
  the bp each step covers, and
  [`bandage_pass_bar()`](https://gmod.org/ggbandage/reference/bandage_pass_bar.md)
  a walk’s copies by pass
- [`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
  writes a region’s cut as GFA, for ggtubemap or other tools
- [`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
  writes the graph spec a figure states, which panbandage and the
  JBrowse graph genome viewer read
- `scale_colour_bandage_*()` and `scale_fill_bandage_*()` give Bandage’s
  colour schemes, and
  [`vcf_frequencies()`](https://gmod.org/ggbandage/reference/vcf_frequencies.md)
  turns a graph VCF into each node’s passes per haplotype, for
  `bandage_layout(frequencies = )`
