# Changelog

## ggbandage 0.1.0

The first release.

- [`bandage_layout()`](https://gmod.github.io/ggbandage/reference/bandage_layout.md)
  lays out a GFA file, or a region of a gfa-to-tabix walk file or node
  and link index, with bandage-core 21.0.0, and returns its nodes,
  edges, walks and labels as data frames.
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  draws them, and the `geom_bandage_*()` layers draw them one part at a
  time
- Name walks in `walks` to lift them out of the graph and
  `facet = "walk"` for a panel each. `layout` takes Bandage’s
  force-directed layout, the default, or one with the reference along x
- [`bandage_walk_rows()`](https://gmod.github.io/ggbandage/reference/bandage_walk_rows.md)
  gives each walk as a bar on its own bp, with the blocks of sequence
  several walks share,
  [`bandage_walk_steps()`](https://gmod.github.io/ggbandage/reference/bandage_walk_steps.md)
  the bp each step covers, and
  [`bandage_pass_bar()`](https://gmod.github.io/ggbandage/reference/bandage_pass_bar.md)
  a walk’s copies by pass
- [`bandage_gfa()`](https://gmod.github.io/ggbandage/reference/bandage_gfa.md)
  writes a region’s cut as GFA, for ggtubemap or other tools
- [`bandage_spec()`](https://gmod.github.io/ggbandage/reference/bandage_spec.md)
  writes the graph spec a figure states, which BandageJS and the JBrowse
  graph genome viewer read
- `scale_colour_bandage_*()` and `scale_fill_bandage_*()` give Bandage’s
  colour schemes, and
  [`vcf_frequencies()`](https://gmod.github.io/ggbandage/reference/vcf_frequencies.md)
  turns a graph VCF into each node’s passes per haplotype, for
  `bandage_layout(frequencies = )`
