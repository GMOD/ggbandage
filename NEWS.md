# ggbandage (development version)

- `bandage_layout()`, `bandage_walk_rows()`, `bandage_gfa()` and
  `bandage_walk_steps()` take `unabridged`, the abridged walks of a walk file to
  read in full: `"auto"`, the default, reads every one where the cut then keeps
  to the browser readers' budgets and none where it does not, `TRUE` every one,
  `FALSE` none, and a character vector those it names. It is the spec's
  `data.unabridged`. A cut used to read every one, which `TRUE` still does, and
  a dense region could take very long
- A cut that leaves walks abridged says how many in a message
- Breaking: in `bandage_walk_rows()`'s `runs`, a stretch with its length only
  has the `kind` `abridged`, where it had bandage-core's label
  `nodes not shown`. The label, now `length only: sequence not read yet`, is the
  object's `abridged$label`, which `autoplot()` writes in the key; the object's
  `not_loaded` is `abridged`
- The graph's key names a node colour by `depth`, `length`, `rank`, `order` or
  `frequency` as a bar of its colours, such as `nodes by depth` over `1 to 5`,
  and one by `node` as `a random hue per node`, with bandage-core 22.1.0. Only
  `position` had a key entry, so a node colour by any other field had no key
- `autoplot()` gives a node width scale a guide, titled by its field, where the
  graph's key does not name it
- Adding any scale with `+`, a `scale_*_bandage_*()` one included, removes its
  channel's entry from the graph's key, and the new scale's guide names the
  channel in its place. A bandage scale used to leave the entry in place, even
  where its limits or scheme differed from the entry's
- `geom_bandage_nodes()` and `geom_bandage_edges()` take a constant in `aes()`,
  such as `aes(alpha = 0.5)`, which they refused with an rlang error, and
  `bandage_spec()` reads a field mapped through the `.data` pronoun

# ggbandage 0.1.0

The first release.

- `bandage_layout()` lays out a GFA file, or a region of a gfa-to-tabix walk
  file or node and link index, with bandage-core 21.0.0, and returns its nodes,
  edges, walks and labels as data frames. `autoplot()` draws them, and the
  `geom_bandage_*()` layers draw them one part at a time
- Name walks in `walks` to lift them out of the graph and `facet = "walk"` for a
  panel each. `layout` takes Bandage's force-directed layout, the default, or
  one with the reference along x
- `bandage_walk_rows()` gives each walk as a bar on its own bp, with the blocks
  of sequence several walks share, `bandage_walk_steps()` the bp each step
  covers, and `bandage_pass_bar()` a walk's copies by pass
- `bandage_gfa()` writes a region's cut as GFA, for ggtubemap or other tools
- `bandage_spec()` writes the graph spec a figure states, which panbandage and
  the JBrowse graph genome viewer read
- `scale_colour_bandage_*()` and `scale_fill_bandage_*()` give Bandage's colour
  schemes, and `vcf_frequencies()` turns a graph VCF into each node's passes per
  haplotype, for `bandage_layout(frequencies = )`
