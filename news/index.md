# Changelog

## ggbandage (development version)

## ggbandage 0.6.0

- **Breaking:** ggbandage draws no rows with one haplotype each:
  `bandage_walk_rows()`, `bandage_synteny_rows()` and
  `geom_bandage_blocks()` are removed. They read from the graph which
  sequence two haplotypes share, which leaves matches out where
  haplotypes differ in their number of copies. Align the haplotypes with
  minimap2 and give the PAF to
  [ggjbrowse](https://github.com/GMOD/ggjbrowse)’s `jbrowse_multiway()`.
  [`vignette("region-pangenomes")`](https://gmod.org/ggbandage/articles/region-pangenomes.md)
  has a script that does this for HPRC haplotypes. The key of
  [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  gives the length of a walk shaded along itself, and
  [`bandage_walk_steps()`](https://gmod.org/ggbandage/reference/bandage_walk_steps.md)
  has each walk’s steps
- **Breaking:** the key `labels$shares` is `labels$haplotypes`, and a
  length on a graph folded to threads says how many haplotypes have it,
  as `skips 70.3 kb, 86 hap.` (bandage-core 45.0.0)
- A skip is a line of round dots, in the drawing and the key, so it
  reads apart from a link, and every link is 1 px wide.
  `links = list(encoding = list(strokeWidth = list(field = "depth")))`
  gives links the width of their walks again (bandage-core 43.0.0)
- A graph with a reference is drawn level by default.
  `layout = list(engine = "fmmm")` draws it as before (bandage-core
  43.0.0)
- An exon’s outline is a box, flat at its ends, and one box runs on over
  the nodes the exon covers, so `g$exons` lists it under the first. None
  is drawn where most genes’ boxes would run into one another
  (bandage-core 43.0.0)
- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  draws a wide region of a walk file under
  `transform = list(list(type = "fold", threshold = "auto"))` several
  times faster, and the same figure: it folds the walks as it reads
  them, where it cut the whole graph first. Names on nodes, a second
  transform and the tube map still take the cut
- The key shows where fewer haplotypes reach a loop’s full length by a
  bar half dark and half pale, as the loop is drawn, and says
  `pale: fewer haplotypes this long`. Its bar was all pale, which read
  as a thick link. `lengths not to scale` appears only where a length is
  not to scale (bandage-core 46.0.0)
- The bundle is built from `@gmod/gfa-tabix` 14.11.1 and
  `@jbrowse/bandage-core` 46.2.0

## ggbandage 0.5.0

- **Breaking:** a label on a folded graph says what a haplotype’s path
  does, `skips 45.5 kb` or `adds 4.9 kb`, and never `deletion` or
  `insertion`. The graph can have a haplotype skip a stretch that its
  own contig has near by. Code that matches the text of a label needs
  the new words (bandage-core 42.0.0)
- A wide region with a gap in the reference folds in seconds again
  (bandage-core 40.4.0)
- A region of a walk file or an index reads faster, a wide one in close
  to half the time: its text was decoded a character at a time
- A forked worker, such as
  [`parallel::mclapply()`](https://rdrr.io/r/parallel/mclapply.html)’s,
  is refused with an error where the parent had already drawn a graph
  too. It used the parent’s engine, and could hang for good
- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  takes `haplotype_genes`, genes on the haplotypes’ own contigs, from a
  GFF3, GTF or BED file or a data frame. Each is outlined and named on
  the nodes its haplotype walks off the reference, so a further copy of
  a gene, which Minigraph-Cactus stores as new sequence, has its name:
  the loop of HG01978#2 at C4 reads `C4A · HG01978#2`. A contig named
  alone, `chrI`, warns where several haplotypes have one, and its genes
  are not drawn
- On a graph with a reference, the force-directed layout hangs each
  small variant on the reference as an open loop, where it could fold
  into a hook and bend the reference, and an inversion’s loop is open.
  What counts as small depends on `width`, and `height` can turn a loop
  off what it lies over, so a figure of another size can take another
  shape, where only its scale changed before. A big insertion is a
  smooth loop
- The bundle is built from `@gmod/gfa-tabix` 14.9.0 and
  `@jbrowse/bandage-core` 42.1.0
- On a graph with a reference, an arrowhead is drawn only on a link that
  goes back along the reference or turns strand, at any `width`, and the
  key says so. A head was drawn on any link with room for one.
  `links = list(arrows = list(every = TRUE))` draws those, and
  `links = list(arrows = list(show = FALSE))` draws none
- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  and `bandage_walk_rows()` warn where haplotypes cross links whose
  segments overlap, as `L a + b + 55M` states. Lengths and positions
  along such a haplotype count the shared sequence twice, and nothing
  said so. An assembly graph with no paths has correct lengths and gives
  no warning
- A lifted haplotype is thinner along a deletion, where it skips part of
  the reference, than along sequence it has, and the key has a row for
  the thin line
- Plots side by side in a patchwork, or in the cells of a grid, each
  wrap their key in their own column. Each key was laid out for the
  whole page’s width, so it ran into the plot beside it, and one over
  another plot could be cut off at the page’s edge. In a patchwork, a
  plot with a key now fills its cell, and keeps its key where
  `guides = "collect"` gathers the others’; a plot under
  `guides(bandage_keys = "none")` lines its panel up with its
  neighbours’, as before
- A row layout, `"anchored"`, `"samplerows"` or `"ordered"`, draws its
  rows the px apart bandage-core lays them, in the layout’s pane, as the
  other layouts are drawn.
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  stretched the rows over the panel’s height, which drew
  `paths = list(show = TRUE)`’s stripes far off their nodes and left out
  the row of a haplotype with no node off the reference
- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)’s
  `height` is `NULL` by default, for a pane as tall as the drawing needs
  at `width`, from 160 px to 800, as `bandage-figure` sizes it: a row
  layout’s rows, or another layout’s own shape, where a wide, flat graph
  lay in a mostly blank 800 px panel. A faceted layout keeps 800. State
  `height` to keep a pane of that size
- Under `paths = list(show = TRUE)` the key names each path beside its
  colour, from the layout’s new `path_key`, and a stripe’s row has its
  `path`, for
  [`aes()`](https://ggplot2.tidyverse.org/reference/aes.html) to map
- `bubbles = list(show = TRUE)` is drawn, where the figure came out the
  same as without it and gave no warning. The new
  [`geom_bandage_halos()`](https://gmod.org/ggbandage/reference/geom_bandage_halos.md)
  draws a halo along the nodes inside each bubble, from the layout’s new
  `halos`.
  [`geom_bandage_labels()`](https://gmod.org/ggbandage/reference/geom_bandage_labels.md)
  writes each bubble’s name and stands a tick over a bubble under 50 bp,
  from `halo_ticks`, and the key has the bubbles’ entry
- A plot makes its node and edge tables once, where each of
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)’s
  path layers made its own
- Under `layout = "anchored"`, an inversion draws as a level line beside
  GRCh38’s row, as long as the stretch read backwards and named with the
  haplotypes that carry it, `inversion, 89 hap.`, and the key names it
  `inversion`
- With no walk lifted, an inversion’s line is near-black with small open
  chevrons, one at the end it is read towards and one each 60 px back
  from it, on a whole chromosome too. It is named `inversion` wherever
  there is room
- A deletion that runs past the region is drawn, as a line that rises
  where its haplotypes leave the reference and ends level with the end
  of the drawn reference. Its label, `skips 11.8 kb`, counts the part
  outside the region too. It was left out of the figure
- The key has a line for haplotypes that break off inside the drawing
  with nothing drawn past them: how many, near which position, and the
  bp the graph lacks of each
- Under a panel per walk, the key says `each walk, across the region`
  where a region is stated, since the shading runs over that stretch and
  is flat past it. It said `start to end`
- A gene’s label is its name alone. `(partly in view)` and
  `(intron in view)` are gone
- While a walk is lifted, a link draws no arrowhead of its own, so every
  arrowhead points the way a walk runs
- A skip draws solid, and so does its arch in the key, where a graph
  without walks dashed both. `graph_key_marks` has no `dash` column
- The key draws every symbol bandage-core gives it. An `inversion` row,
  and bandage-core 33.6.0’s row for sequence off the reference’s path,
  had words and no symbol
- ggbandage needs ggplot2 4.0.0, whose
  [`geom_label()`](https://ggplot2.tidyverse.org/reference/geom_text.html)
  takes the `border.colour` and `text.colour` the labels are drawn with
- A faceted figure’s key says what the panels’ ramps run over: a walk
  shaded by reference position read `each walk, start to end`. Ramps
  that differ between panels are named in words, where the key said
  nothing of them
- `bandage_synteny_rows()` deals no two genes one colour, where a
  seventh gene took the first one’s, and its legend wraps where it ran
  off the plot. A block shorter than `overlap` that lies whole in a gene
  takes that gene’s class, where it was keyed `no gene`
- A node table’s missing value is no value, where it was written on the
  node as `NA` and coloured as a class of its own. Node names given as
  numbers match the graph’s from 100000 up, in a node table and in
  `frequencies`, where R wrote `1e+05`, and a frequency of `NA` is as
  one not given
- A deletion or a site on a node the reference walks twice is measured
  at the visit its links join. It was measured at the first visit, so on
  a graph with a collapsed repeat a skip’s label could be a repeat copy
  too long or too short, and a site small enough to hide could stay
  drawn
- The key’s line for hidden variants counts the reference a hidden
  deletion spans, so `N variants < X hidden` holds for every one of them
- A graph whose reference lies in several walk records over one stretch
  is drawn without folding its small variants, with a warning. The fold
  kept the first record alone and drew the rest of the reference as a
  variant
- A haplotype named by a word, as `HG002#mat`, counts once over its
  contigs when small variants are folded
- The key and the panels name a lifted walk by the walk picked, or by
  its label, where a folded graph could name another haplotype on the
  same path. The key’s swatch for a lifted walk is the colour the walk
  is drawn in when the scale states its own colours
- A node table’s column of numbers has a continuous colour scale by
  default, where each number was a class of its own. An ordinal scale or
  a scale whose domain is given as text still colours it by class
- Links have a thickness row of their own in the key where their width
  scale differs from the nodes’, beside `Node thickness`
- The reference-position ramp runs over one contig, the region’s or else
  the longest, and the key names it. Nodes of two contigs at the same
  position had the same colour
- With no region given, that ramp runs from the start of the reference
  drawn to its end. It ran from the middle of the first node to the
  middle of the last, so nine 5 Mb nodes were keyed `3-43 Mb (40 Mb)`,
  and a reference of one 700 kb node was half red and half magenta
- Folding small variants keeps a large change made of several small
  alleles, as a 500 kb deletion through two 300 bp alleles. Each allele
  was sized alone, so the whole deletion was folded away
- A ribbon between two walk rows turns over where a single node is
  inverted, as it does over an inversion of several nodes
- A node or link with an `alpha` under 1 has one tone along its length.
  A node coloured by reference position had a dark bead at each step of
  the ramp, where the strokes it is drawn in overlap. What lies under
  such a node or link no longer shows through it
- `bandage_walk_rows()` warns where it draws the rows against another
  walk than `reference` names, as a walk file is stored along one
  reference, or a graph may have no walk of that name. It drew them
  against the graph’s own reference and said nothing
- A graph drawn with no link, such as one node alone or a graph folded
  to its reference, draws, where
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  stopped with `object 'x' not found`
- A stretch in the key has the fewest decimals that place its ends, as
  `chr15:15.43-15.44 Mb (10 kb)`
- On walk rows, gene names that would meet take higher lines over the
  reference’s bar, each on a line to its box, and a note counts the
  genes there is no room to name, `20 genes not named`. They were left
  out with nothing to say so
- The walk rows’ key shows a gene as a box round a grey bar, where its
  white box looked like the one for sequence left out of the graph
- [`vcf_frequencies()`](https://gmod.org/ggbandage/reference/vcf_frequencies.md)
  leaves out a site where no allele is called, `AN=0`, with a warning
  that counts such sites. It gave the reference allele 100%. A site
  whose `AF` or `AC` has another number of alleles than `AT` takes the
  next source, the counts or the genotypes, where it stopped with
  `invalid 'times' argument`
- The key has a row for a node or link thickness by any field, such as
  `length 1 bp to 158 bp`, a bar per class on a threshold or ordinal
  scale, and a bar for nodes with no value. ggplot2’s guide stood in for
  some of these, and a node with no frequency drew as thick as one at
  100% with nothing in the key
- A walk takes a colour stated as
  [`rgb()`](https://rdrr.io/r/grDevices/rgb.html), `hsl()` or a hex with
  alpha, as
  [`viridisLite::viridis()`](https://sjmgarnier.github.io/viridisLite/reference/viridis.html)
  gives. It was drawn in the default blue with no warning
- A walk’s key gives the stretch its shading covers. With a region
  stated and `context` round it, the key gave the whole cut’s: 90.8 kb
  for GRCh38 at KIV-2, where the colours cover 30.8 kb
- On walk rows from a GFA, a walk that ends on the reference partway
  through reads `≥ 293 bp`, where it read `293 bp (−168 bp)` as if the
  rest were deleted. The file does not say whether the contig goes on
- A deletion that runs past the region keeps its label among the lengths
  of other skips, and lit haplotypes that take it are drawn clear of
  those that do not
- An exon’s outline follows its node round a bend, and reaches the
  outermost strand where a walk passes a node several times
- A layout with no `height` is tall enough for its arches, which ran off
  the pane of a flat graph
- A gene with one `gene_id` at two places in a GTF is a gene at each,
  where it was one gene over all the sequence between them

## ggbandage 0.4.0

- The bundle is built from `@jbrowse/bandage-core` 31.0.1
- The key gives a thickness scale as one wedge, thin end to thick,
  beside its range, `1 to 4 walks` or `AF 10% to 100%`, where it drew a
  bar each for the most, the half and the least. `graph_key` gains a
  `fromPx` column, a wedge’s thin end, beside `px`, its thick end

## ggbandage 0.3.0

- The bundle is built from `@gmod/gfa-tabix` 14.1.0 and
  `@jbrowse/bandage-core` 30.3.0
- A force layout folds sites too small to draw, under 2π node
  thicknesses, and says so in one key line,
  `351 sites under 1 kb folded, 10 carried by most haplotypes`, for a
  graph folded to threads too. An allele too small to draw in place of
  reference that is not draws as one dashed skip labelled with the
  reference it skips, and a long skip is laid out as long as the
  reference it replaces
- A graph whose reference lies on more than one contig is laid out by
  force, where the layouts along the reference drew one contig over
  another
- Sample rows and the anchored layout draw a walk-file departure over
  the reference it skips, where a deletion spanning the window left its
  row empty

## ggbandage 0.2.0

- A gene the drawing holds only part of is labelled
  `TNXB (partly in view)`, where it read `TNXB · 13.5 of 68.2 kb`, and
  the label is never cut to `TNXB …`. Gene names stand on a pale backing
  with no gold frame, so gold marks exons alone. The keys say
  `skips part of GRCh38 chr6` for a skip and `off GRCh38 chr6's path`
  for sequence off the reference, in the graph’s key and the walk rows’
  key alike (bandage-core 29.0.0)

- A skip that no walk takes is drawn as a thin dashed link at its link’s
  width, set apart from the dark chains of short nodes off the
  reference, with the key’s swatch to match (bandage-core 29.1.1)

- [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  no longer adds a `depth` legend to a graph whose nodes are all one
  width, such as a segment index, which has no walks to count

- Exon outlines are gold rings drawn over the nodes, as bandage-core’s
  figure draws them: each clears the node’s ink and any walks lifted on
  it, by the width core gives each exon in each panel, and outlines that
  touch join into one. They sat under the nodes, as wide as the node
  alone, so lifted walks covered all but scraps of them.
  [`geom_bandage_genes()`](https://gmod.org/ggbandage/reference/geom_bandage_genes.md)’s
  `outline` is the ring’s width in px, core’s 2 by default, where it was
  how far the outline reached past the node, 3 by default; add the layer
  after the nodes. The rings are cut with polyclip, now imported, so
  every device draws them (bandage-core 28.3.0)

- `labels = list(loops = list(field = "sample"))`, or `"walk"` or
  `"haplotype"`, names each loop off the reference by the walks that
  step on exactly its nodes, before its length: up to `max` names (3 by
  default), then `+N`, then a count. A folded thread, or a walk whose
  run of nodes is drawn merged into a longer loop, is counted as similar
  and never named. Where no spot along the loop is free, the names stand
  beside it on a leader (bandage-core 28.1.0)

- `nodes = list(encoding = list(color = list(field = "sample")))`, or
  `"walk"` or `"haplotype"`, colours each node by the one sample whose
  walks step on it, and in the colour for no value where several samples
  do, none does, or the cut did not load every step of every walk. The
  node table gains `walk`, `sample` and `haplotype` columns, `walk`
  where no walk is lifted. A loop named by the same field takes its
  sample’s colour, which
  `labels = list(loops = list(encoding = list(color = )))` states
  otherwise, by a `field` or a `value` (bandage-core 28.2.0)

- A node table column named as a node field of the grammar’s, such as
  `sample` or `depth`, is warned of, since the field stands in for it

- [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  draws a layout whose nodes a node table column colours, such as
  `nodes = list(encoding = list(color = list(field = "allele")))`; it
  stopped with `object 'allele' not found`, as the column was not among
  the nodes’ columns

- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  warns of every key it is given that the drawing is made without,
  naming the key and why. Another layout mode’s key, such as
  `layout = list(mode = "anchored", engine = "stress")` or `tubes`
  outside a tube map; a key whose own part is off, such as
  `facet = "walk"` with one walk lifted or `sites = list(ticks = )` with
  no fold step; a walk `walks` names twice; and a name that matches
  nothing in the graph, such as a `layout = list(along = )` or
  `data = list(reference = )` no walk has, a haplotype in `haplotypes`
  no walk bears, or `frequencies` for nodes the graph does not hold. It
  warned only of a walk in `walks` that no walk has and of a node table
  column no node has; the rest drew without a word, and `frame = "view"`
  stopped with an error. What the graph decides for a key left unset is
  not said

- The anchored layout is `layout = "anchored"`, where it was `"auto"`,
  and `"auto"` is an error that says to write `"anchored"` (bandage-core
  28.0.0)

- A node’s and a link’s `frequency` is the share of the graph’s
  haplotypes that pass it, never above 1, where it was passes per
  haplotype and reached 1.91 on a node of C4’s repeat. The node and link
  tables gain `haplotypes`, the haplotypes that pass, each counted once,
  which a channel’s `field` and
  [`aes()`](https://ggplot2.tidyverse.org/reference/aes.html) take. An
  `AF` tag and a `frequencies` table stand as given, so a table from
  [`vcf_frequencies()`](https://gmod.org/ggbandage/reference/vcf_frequencies.md),
  which counts passes and can pass 1, draws as it did

- A channel that states only a `scale` keeps its default’s field:
  `nodes = list(encoding = list(strokeWidth = list(scale = list(range = c(1, 10)))))`
  is by depth over 1 to 10 px, where it drew every node 10 px wide.
  `NA`, the spec’s `null`, turns off the two channels that can be off,
  as `nodes = list(encoding = list(opacity = NA))`, which fades nothing
  under a lift, and `sites = list(encoding = list(lightness = NA))`;
  [`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
  writes it back as `NA`

- A node or link colour on a `threshold` or `ordinal` scale is keyed as
  a chip for each class the drawing holds, where one gradient bar stood
  for them all. A `log` scale’s domain starts above zero, where a log
  width by depth or length gave no node a width; a width `range` stated
  wide to thin is the scale reversed, where it drew every node at the
  first width; and a `domain` of names under a `linear`, `log`, `sqrt`
  or `threshold` scale is refused, as is a `log` scale’s stated `domain`
  that starts at 0 or less

- A spec may name its JSON Schema as `$schema`, which was refused as an
  unknown key, and `labels = list(nodes = list(field = "lifted"))` is
  refused. A `merge` step stops a chain where a walk starts or ends, so
  every walk keeps its length, and a walk an `unstrand` step turns round
  keeps its coordinates, so its progress, passes and genes lie where
  they do without the step

- Four key rows say less: a short deletion’s row, the off-reference
  chip, a haplotype in pieces, and a compressed layout’s
  `lengths not to scale` (bandage-core 27.2.2)

- Node names from `labels = list(nodes = list(field = ))` no longer
  cover each other: a name with no free spot along its node stands
  beside it on a leader, and no length covers a name.
  `lengths = list(show = FALSE)` hides loop lengths too. A gene’s leader
  stops at its exon outline near the pin, the thickness key writes no “0
  walks” row, and a walk facet’s panels follow the order `walks` names
  them (bandage-core 27.2.1)

- `bandage_synteny_rows()` draws walks that share blocks in many orders,
  such as a mitochondrial genome’s circles, each as a row of block
  arrows on its own bp, coloured by the gene each block helps build,
  whole or a piece, with whole genes bracketed and named above their
  rows. Grey ribbons join sequence on the same node in adjacent rows,
  each pass pairing once, twisted where the rows read it opposite ways;
  they come from the walks’ steps, or from a table. Blocks come from a
  BED or from the steps, genes from a gene file, and dashed marks can
  say where molecules were joined. `vignette("walk-rows")` has the
  Toxoplasma circles.
  [`bandage_walk_steps()`](https://gmod.org/ggbandage/reference/bandage_walk_steps.md)
  has each step’s `strand`

- A lifted walk that is a circle, one whole record whose last step a
  link joins back to its first, draws that closing step, so a circular
  molecule such as a mitochondrial genome is drawn closed

- A gene on a walk that passes a node twice lands on every pass, where
  it landed on the first alone: coxIII on the Toxoplasma circle
  `circle9` is drawn whole, `covered` 1 where it was 0.69

- `layout = list(mode = "force", along = "R")` moves nodes only: layouts
  along one walk share one map whatever their `data$reference` or
  `genes`, so a panel per walk, each pinning its genes on its own
  reference, draws one map. Genes never move a node

- Nodes can be named from a table: `data = list(nodes = list(url = ))`
  names a TSV whose header starts `node`, a row per node by its segment
  name, or `data = list(nodes = <data frame>)` gives one, and
  `labels = list(nodes = list(field = "label"))` writes each node its
  `label` in bold on a white backing at its middle, drawn by
  [`geom_bandage_labels()`](https://gmod.org/ggbandage/reference/geom_bandage_labels.md).
  Each column is a node field, so
  `nodes = list(encoding = list(color = list(field = )))` colours by one
  too, and a column no node has is a warning

- A figure writes a length only on the node, loop or skip it names, the
  biggest event first, where it stood lengths off their marks on
  leaders, a dozen or more around one loop. A deletion drawn as an arch
  writes the reference bp it leaves out, as `18.1 kb`. A length the
  drawing has no room for on its mark is left out, and a placeholder’s
  is counted under the key’s length only row, as
  `3 unlabelled, 700 bp or less each`

- A gene’s leader keeps clear of other names’ chips unless both names
  are pinned on one point, so a leader no longer runs past a neighbour’s
  chip to a node that then reads as the neighbour’s. A gene whose pin
  lies past the drawing is no longer counted among the genes left
  unnamed

- A crowded figure names its genes beside their pins only, thinned
  evenly, where it named every gene somewhere, many far off on long
  leaders: names rank by the exon bp drawn, then gene length, nearness
  to the region’s middle and name. Genes pinned on one point are named
  once with a count, as `CFH +4`, and the key says under the gene
  outline how many are named, as `8 of 20 genes named`

- The key’s marks read apart at a glance: a deletion’s row draws its
  arch, solid or dashed as the drawing paints it, over three reference
  nodes in the position colours, `deletion from K12 chr`, where a bare
  arch said `skips K12 chr sequence`, and its thickness rows say
  `deletion of 12 kb`; a line end’s row draws its tip leaving a node,
  `continues outside the region`; and a plain link has no row. The
  swatches come from bandage-core’s own geometry, the object’s new
  `graph_key_marks`, a row a point, and `graph_key` has `motifWidth`
  where it had `dashed` and `arch`

- A walk row’s hollow mark keeps its words in a shorter figure: where
  `106 kb · length only` does not fit the mark at full size it is
  written smaller, down to 5.5 pt, then as the length alone, `106 kb`,
  and left out only where that does not fit either. Eleven rows in a 4.5
  in tall figure lost every label, since the text was a hair taller than
  the marks. The object’s `abridged$marks` has the length alone as
  `short`

- The warning for a gene file that names the reference’s contigs
  otherwise pairs each contig with the file’s name for the same
  chromosome, such as `c("chr6" = "NC_000006.12")`, where it paired it
  with the first name in the file. Where the file has no one name for
  the chromosome, the pair has `<name>` for the reader to fill in from
  the names listed

- `bandage_walk_rows()` takes `genes`, a gene file of the reference as
  [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  takes it.
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  draws a box round each gene on the reference’s row with its name
  above, and keys it `gene on GRCh38`. The object has the boxes as
  `genes`

- A new vignette, Genes, covers the gene file, contig names, which genes
  are drawn and named, restyling with
  [`geom_bandage_genes()`](https://gmod.org/ggbandage/reference/geom_bandage_genes.md),
  genes on walk rows and the limitations, with a worked example at C4.
  The README has a Genes section

- `genes` reads a file named `.gtf` or `.gtf.gz` as format `gtf`, which
  bandage-core 24.0.0 takes, where it was read as `gff3`, and
  `genes = list(data = list(url = , format = list(type = "gtf")))`
  states it for a file named otherwise

- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md),
  `bandage_walk_rows()`,
  [`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
  and
  [`bandage_walk_steps()`](https://gmod.org/ggbandage/reference/bandage_walk_steps.md)
  take `unabridged`, the haplotypes of a walk file to read in full.
  Where haplotypes carry long extra sequence, such as a repeat array, a
  region can be too large to read whole, and a cut reads as many
  haplotypes in full as it can and draws the rest of that sequence as
  hollow marks that show only its length. `"auto"`, the default, does
  that; a character vector names haplotypes to read for certain, before
  as many of the others as fit; `list(only = c("HG002#1"))` reads those
  it names for certain and no others; `TRUE` reads every one for
  certain; and `FALSE` reads none in full. A lone `"all"` or `"none"`,
  in any case, is `TRUE` or `FALSE`, and among several names either word
  is a name. The strings `"true"` and `"false"` are refused with a
  pointer to `TRUE` and `FALSE`. A cut used to read every one, which
  `TRUE` still does, and a dense region could take very long

- The spec’s `data.unabridged`, in a layout’s `spec` and in what
  [`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
  writes, holds the grammar’s values and never a logical: `"all"`,
  `"none"`, a list of names or `list(only = )` a list of names, with
  `"auto"` left unsaid. `data = list(unabridged = )` takes those and
  what the argument takes

- Under `"auto"` or a vector of names, a message lists the haplotypes a
  cut drew as length only, up to five by name with the length of each,
  such as `4 of 8 haplotypes are drawn as length only over c:1-30`, and
  adds a line for each whose sequence could not be read. Nothing is
  printed when every one was read, or with `FALSE` or `list(only = )`,
  which ask for that

- A haplotype read for certain that is too large to read in full, that
  was left length only to make room for the others read in full, or
  whose sequence could not be read, is an error in the reader’s words, a
  sentence for each case, such as
  `Y#1 stays length only to make room for the haplotypes read in full. Read fewer haplotypes in full.`
  A figure’s cut has no limit on what it reads, so a haplotype is too
  large or left for room only where a caller sets one. So is a name in
  `unabridged` that matches no haplotype of the cut, such as a misspelt
  sample:
  `No haplotype over c:1-30 matches "Nope" or "Y#2" in unabridged: name each by sample ("P"), haplotype ("P#1") or sequence ("P#1#c")`

- A hollow mark is pale grey under a solid grey rim, in a graph and in
  walk rows, where a walk row’s mark had the hairline of the white boxes
  for sequence a bar does not draw. A walk row’s mark with room carries
  its length inside, such as `106 kb · length only`, and both keys read
  `length only: sequence not read` over the haplotypes that have one,
  such as `3 of 90 haplotypes`. The shared blocks past the three filled
  ones are a darker grey, so they do not read as hollow marks

- A walk row’s key reads `sequence not on GRCh38#0's path` for its
  charcoal stretches, as the graph’s key does, where it read
  `off the GRCh38 path`

- Breaking: in `bandage_walk_rows()`’s `runs`, a stretch with its length
  only has the `kind` `abridged`, where it had the key’s words for it.
  The key’s words are the object’s `abridged$label`, with
  `abridged$count` and `abridged$marks` for the count under them and the
  words inside each mark; the object’s `not_loaded` is `abridged`

- The bundle is built from `@gmod/gfa-tabix` 13.4.1 and
  `@jbrowse/bandage-core` 29.1.1

- The graph’s key names a node colour by `depth`, `length`, `rank`,
  `order` or `frequency` as a bar of its colours, such as
  `nodes by depth` over `1 to 5`, and one by `node` as
  `a random hue per node`, with bandage-core 22.1.0. Only `position` had
  a key entry, so a node colour by any other field had no key

- [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  gives a node width scale a guide, titled by its field, where the
  graph’s key does not name it

- Adding any scale with `+`, a `scale_*_bandage_*()` one included,
  removes its channel’s entry from the graph’s key, and the new scale’s
  guide names the channel in its place. A bandage scale used to leave
  the entry in place, even where its limits or scheme differed from the
  entry’s

- [`geom_bandage_nodes()`](https://gmod.org/ggbandage/reference/geom_bandage_nodes.md)
  and
  [`geom_bandage_edges()`](https://gmod.org/ggbandage/reference/geom_bandage_edges.md)
  take a constant in
  [`aes()`](https://ggplot2.tidyverse.org/reference/aes.html), such as
  `aes(alpha = 0.5)`, which they refused with an rlang error, and
  [`bandage_spec()`](https://gmod.org/ggbandage/reference/bandage_spec.md)
  reads a field mapped through the `.data` pronoun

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
- `bandage_walk_rows()` gives each walk as a bar on its own bp, with the
  blocks of sequence several walks share,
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
