# Gallery

Every snippet runs on its own, reading the hosted files below. The two
figures of haplotype rows are shell commands, run in a clone of the
[ggbandage repository](https://github.com/GMOD/ggbandage). [Haplotype
rows of a
region](https://gmod.org/ggbandage/articles/region-pangenomes.html#haplotype-rows-of-a-region)
lists the tools they need.

## The data files

| Variable | File | How it was made |
|----|----|----|
| `walks` | HPRC v2.1 GRCh38 walk file | `gfa-to-tabix hprc-v2.1-mc-grch38.gfa --walks --refs GRCh38 -o hprc-v2.1-mc-grch38`, with gfa-to-tabix 5.0, which writes walk format 8: the `.walks.gz` with its `.idx` directory, recording every place a haplotype leaves GRCh38 and rejoins it as a departure |
| `index` | HPRC v2.1 GRCh38 segment index | `gfa-to-tabix hprc-v2.1-mc-grch38.sv.gfa.gz --layout anchored -o hprc-v2.1-mc-grch38.anchored`, with gfa-to-tabix 2.0.0, which writes format 2: nodes and links in one `.graph.bed.gz`. `anchored` is the layout: every node filed under the reference interval its bubble hangs from |
| `genes` | UCSC hg38 ncbiRefSeq GFF3, bgzipped and tabix-indexed | Hosted by JBrowse, used as is |
| `syng` | C4 syng graph from 90 haplotypes | [build.sh](https://github.com/GMOD/jbrowse-plugin-graphgenomeviewer/blob/main/test_data/syng/build.sh) runs [impg](https://github.com/pangenome/impg) on odgi’s C4 test haplotypes |

The HPRC graphs are the files behind the [JBrowse HPRC
tutorial](https://jbrowse.org/jb2/docs/tutorials/pangenome_hprc/). [Your
own data](https://gmod.org/ggbandage/articles/region-pangenomes.md) has
the steps for another graph.

## CFHR3 and CFHR1 deleted in one haplotype

`chr1:196,640,001-196,900,000`

![The CFH locus with GRCh38, HG00097 and HG02055 lifted together, each
shaded along its own length: GRCh38 grey, HG00097 cyan to blue and
HG02055 pink to plum. The three run level side by side, GRCh38 and
HG00097 straight on through CFHR3 and CFHR1, and HG02055 alone takes the
edge that skips both genes, a thin arc over them, which the key gives as
skipping part of GRCh38 chr1. The key gives each walk’s length, GRCh38
and HG00097 260 kb and HG02055 175 kb](gallery/cfh_overlay.png)

The CFH locus with GRCh38, HG00097 and HG02055 lifted together, each
shaded along its own length: GRCh38 grey, HG00097 cyan to blue and
HG02055 pink to plum. The three run level side by side, GRCh38 and
HG00097 straight on through CFHR3 and CFHR1, and HG02055 alone takes the
edge that skips both genes, a thin arc over them, which the key gives as
skipping part of GRCh38 chr1. The key gives each walk’s length, GRCh38
and HG00097 260 kb and HG02055 175 kb

``` r

library(ggbandage)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

cfh <- "chr1:196,640,001-196,900,000"
haps <- c("HG00097#1", "HG02055#1")
schemes <- c(GRCh38 = "grey", "HG00097#1" = "blue", "HG02055#1" = "purple")
progress <- lapply(names(schemes), function(w) list(name = w, encoding = list(color = list(field = "progress", scale = list(scheme = schemes[[w]])))))
g <- bandage_layout(walks, region = cfh, haplotypes = haps, walks = progress, genes = genes, width = 770, height = 190)
autoplot(g)
```

## KIV-2 repeats, from 6 to 31

`chr6:160,600,001-160,665,000`

- Each repeat is about 5.5 kb. Repeats of one kind are at least 98%
  identical to one example of it
- Most repeats match many others equally well, so nothing says which
  copy in one row is which in the next. The grey ribbon joins the arrays
  as a whole

![Eight rows at the KIV-2 repeat of the LPA gene, all at one scale, each
repeat an arrow: GRCh38 has 6, and the haplotypes below have 10, 13, 16,
20, 25, 29 and 31. The last repeat of every row is green, for the third
kind, and nearly all others are blue, for the first. GRCh38 and
HG00097#1 have one orange repeat, of the second kind, and HG01167#1 has
nine, most of them at the start of its array. Pink ribbons join the
sequence on either side of the array from row to row, and a grey one
joins the arrays whole](gallery/kiv2_rows.png)

Eight rows at the KIV-2 repeat of the LPA gene, all at one scale, each
repeat an arrow: GRCh38 has 6, and the haplotypes below have 10, 13, 16,
20, 25, 29 and 31. The last repeat of every row is green, for the third
kind, and nearly all others are blue, for the first. GRCh38 and
HG00097#1 have one orange repeat, of the second kind, and HG01167#1 has
nine, most of them at the start of its array. Pink ribbons join the
sequence on either side of the array from row to row, and a grey one
joins the arrays whole

``` sh
scripts/build-synteny-rows.py chr6:160600001-160665000 kiv2_rows HG00097#1,HG02055#1,HG00438#2,HG02074#1,NA18959#1,HG01167#1,HG01891#2
scripts/draw-synteny-rows.R --repeats kiv2_rows
```

## Amylase haplotypes with one to seven copies of AMY1

`chr1:103,550,001-103,800,000`

- `AMY1` stands for `AMY1A`, `AMY1B` and `AMY1C`, whose transcripts are
  identical
- `AMY2A differs` is a copy with 50 to 95% of the AMY2A transcript.
  GRCh38’s is the pseudogene `AMYP1`, which the RefSeq gene file does
  not have
- A lavender ribbon is one of several equally good matches, so it does
  not say which copy came from which

![Six rows at the amylase genes, all at one scale, each gene a named
arrow on the haplotype’s own sequence. AMY1 has 3 copies in GRCh38, 7 in
HG00329#1, 2 in HG00097#1, 1 in HG00639#2, 2 in HG02668#2 and 3 in
HG02145#1. HG02668#2 and HG02145#1 repeat AMY2B, AMY2A and AMY1
together, two and three times over, and HG00097#1 has no whole AMY2A.
Some copies of AMY1 in GRCh38, HG00329#1 and HG00097#1 point left.
Ribbons join each row to the row above: pink where two stretches match
each other best, lavender where another place matches as well, and
crossed where one row has the stretch
reversed](gallery/amylase_rows.png)

Six rows at the amylase genes, all at one scale, each gene a named arrow
on the haplotype’s own sequence. AMY1 has 3 copies in GRCh38, 7 in
HG00329#1, 2 in HG00097#1, 1 in HG00639#2, 2 in HG02668#2 and 3 in
HG02145#1. HG02668#2 and HG02145#1 repeat AMY2B, AMY2A and AMY1
together, two and three times over, and HG00097#1 has no whole AMY2A.
Some copies of AMY1 in GRCh38, HG00329#1 and HG00097#1 point left.
Ribbons join each row to the row above: pink where two stretches match
each other best, lavender where another place matches as well, and
crossed where one row has the stretch reversed

``` sh
scripts/build-synteny-rows.py chr1:103550001-103800000 amylase_rows HG00329#1,HG00097#1,HG00639#2,HG02668#2,HG02145#1
scripts/draw-synteny-rows.R --arrows --genes=RNPC3,AMY2B,AMY2A,AMY1 amylase_rows
```

## CYP2D6 deletion as a black edge past the gene

`chr22:42,118,000-42,136,000`

![Force-directed layout of CYP2D6 from the hosted index, GRCh38 coloured
by position from red at the left to magenta at CYP2D7 at the right,
exons outlined in gold: GRCh38 runs level past NDUFA6-DT and through
CYP2D6 to CYP2D7, and a dotted black edge labelled skips 12.2 kb arches
over it from before NDUFA6-DT to past CYP2D6, the route of haplotypes
that skip the gene. A shorter one before NDUFA6-DT skips 2.8 kb of
GRCh38, and non-reference sequence hangs below in charcoal loops, one
under NDUFA6-DT and two at the right](gallery/cyp2d6_deletion.png)

Force-directed layout of CYP2D6 from the hosted index, GRCh38 coloured
by position from red at the left to magenta at CYP2D7 at the right,
exons outlined in gold: GRCh38 runs level past NDUFA6-DT and through
CYP2D6 to CYP2D7, and a dotted black edge labelled skips 12.2 kb arches
over it from before NDUFA6-DT to past CYP2D6, the route of haplotypes
that skip the gene. A shorter one before NDUFA6-DT skips 2.8 kb of
GRCh38, and non-reference sequence hangs below in charcoal loops, one
under NDUFA6-DT and two at the right

``` r

library(ggbandage)

index <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38.anchored.graph.bed.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

g <- bandage_layout(index, region = "chr22:42,118,000-42,136,000", genes = genes, width = 840, height = 400)
autoplot(g)
```

## KIV-2 expansions as loops off GRCh38

`chr6:160,616,004-160,646,753`

- `context = 15000` keeps 15 kb of GRCh38 past each end of the region,
  so the reference runs in straight before it reaches the array
- Minigraph-Cactus stores copies beyond GRCh38’s as new sequence rather
  than as extra turns round one copy, so read an expansion from the
  lengths in the key, not from the number of loops
- A loop is longer where the walk has more sequence, but not to scale
  with GRCh38’s line
- The loops are more copies of the repeat that GRCh38 has, and align to
  it at 95% identity or more. [KIV-2
  repeats](#kiv-2-repeats-from-6-to-31) has each haplotype’s repeats,
  found on its own sequence

![Force-directed KIV-2 array with GRCh38, HG00133 and HG00097 lifted
together, each shaded along its own length from light to mid-tone:
GRCh38 grey, HG00133 cyan to blue and HG00097 yellow to red-orange.
GRCh38 runs right and then turns up, and where walks share nodes their
lanes run side by side. HG00133 and HG00097 share one small round loop
at the turn. Of the three walks shown, only HG00133 runs the long loop
at the lower right and the tiny loop half way along the first stretch,
sequence GRCh38 and HG00097 lack. Minigraph-Cactus stores copies beyond
GRCh38’s as new sequence rather than as extra turns round one copy, so
the expansion shows in the loops’ length, not in the number of loops.
The key gives each walk’s length: GRCh38 30.8 kb, HG00133 164 kb and
HG00097 52.9 kb](gallery/kiv2_overlay.png)

Force-directed KIV-2 array with GRCh38, HG00133 and HG00097 lifted
together, each shaded along its own length from light to mid-tone:
GRCh38 grey, HG00133 cyan to blue and HG00097 yellow to red-orange.
GRCh38 runs right and then turns up, and where walks share nodes their
lanes run side by side. HG00133 and HG00097 share one small round loop
at the turn. Of the three walks shown, only HG00133 runs the long loop
at the lower right and the tiny loop half way along the first stretch,
sequence GRCh38 and HG00097 lack. Minigraph-Cactus stores copies beyond
GRCh38’s as new sequence rather than as extra turns round one copy, so
the expansion shows in the loops’ length, not in the number of loops.
The key gives each walk’s length: GRCh38 30.8 kb, HG00133 164 kb and
HG00097 52.9 kb

``` r

library(ggbandage)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
kiv2 <- "chr6:160,616,004-160,646,753"

haps <- c("HG00133#2", "HG00097#1")
progress <- lapply(c("GRCh38", haps), function(w) list(name = w, encoding = list(color = list(field = "progress"))))
g <- bandage_layout(walks, region = kiv2, haplotypes = haps, walks = progress, layout = list(mode = "force", engine = "fmmm"), context = 15000, width = 580, height = 330)
autoplot(g)
```

## RHD deletion and duplication in an impg syng graph

`chr1:25,250,000-25,450,000`

The RHD syng graph is a region-specific pangenome.
`scripts/build-syng-region.sh` cuts the region from the HPRC walk file
to find each haplotype’s contig span, fetches those spans from GenBank,
and builds the graph with [impg](https://github.com/pangenome/impg).
ggbandage ships it in `inst/extdata`.

- The Rhesus boxes either side of RHD share many of their nodes, so
  GRCh38 walks them twice
- HG01106#1 walks the RHD loop twice, so it has a second RHD; it is 69
  kb longer than grch38. A walk that steps a node again draws a thread
  for each time through it, so the loop carries two blue threads
- Five of the 18 other haplotypes span about 132 kb. They walk the boxes
  once and skip RHD, the deletion that most often makes blood
  RhD-negative. HG01258#2, in purple, is one
- HG03688#1’s walk is as short, but that haplotype has RHD: impg left
  the last 70 kb of its 202 kb out of the graph, so its walk stops after
  RHD

![Force-directed syng graph of RHD with RHD, TMEM50A and RHCE labelled
and three walks lifted: grch38 in dark grey, HG01106#1 in blue and
HG01258#2 in purple. Round the loop at the top, labelled RHD, run one
grey grch38 thread and two blue HG01106#1 threads side by side, since
HG01106#1 goes round that loop twice. HG01258#2 skips the RHD loop and
runs down past TMEM50A and round to RHCE. Across the region grch38 has
202 kb, HG01106#1 272 kb and HG01258#2 132 kb](gallery/syng_rhd.png)

Force-directed syng graph of RHD with RHD, TMEM50A and RHCE labelled and
three walks lifted: grch38 in dark grey, HG01106#1 in blue and HG01258#2
in purple. Round the loop at the top, labelled RHD, run one grey grch38
thread and two blue HG01106#1 threads side by side, since HG01106#1 goes
round that loop twice. HG01258#2 skips the RHD loop and runs down past
TMEM50A and round to RHCE. Across the region grch38 has 202 kb,
HG01106#1 272 kb and HG01258#2 132 kb

``` r

library(ggbandage)

genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

rhd_syng <- system.file("extdata", "rhd.syng.gfa.gz", package = "ggbandage")
dup <- "HG01106#1"
del <- "HG01258#2"
flat <- function(walk, scheme) list(name = walk, encoding = list(color = list(field = "walk", scale = list(scheme = scheme))))
lifted <- list(flat("grch38", "grey"), flat(dup, "blue"), flat(del, "purple"))
named <- list(data = list(url = genes, names = c("RHD", "TMEM50A", "RHCE")))
g <- bandage_layout(rhd_syng, walks = lifted, genes = named, width = 650, height = 330)
g$exons <- g$exons[0, ]
autoplot(g)
```

## C4 in two graph builders, the same haplotype in each

`chr6:31,972,047-32,055,647`

- The left graph is cut from the HPRC Minigraph-Cactus walk file, and
  the right is the syng graph of [C4 copies as
  threads](#c4-copies-as-threads-round-an-impg-syng-graph)
- In the syng graph each C4 copy is one pass round the ring, so
  `encoding = list(color = list(field = "pass"))` finds HG01978#2’s
  three copies there, and `passes` names each by its number, from 0
- In the Minigraph-Cactus graph each copy has nodes of its own, so
  HG01978#2 steps no node twice there and has no passes to find. The
  snippet states them through `passes`, handing it the syng graph’s
  `sy$passes` in bp along the walk, so the same bp of HG01978#2 take the
  same colour in both graphs
- The Minigraph-Cactus cut keeps about 1 kb of flank past each end, so
  the snippet shifts the passes by that flank
- [`bandage_pass_bar()`](https://gmod.org/ggbandage/reference/bandage_pass_bar.md)
  draws the copies along the walk
- In the Minigraph-Cactus graph, copy 1 is a loop off GRCh38’s path, and
  the loop’s last stretch is the start of copy 2, which runs on along
  GRCh38’s line. In the syng graph, all three are passes round the ring,
  which GRCh38 runs twice
- The snippet turns off each graph’s key, since the labels on the graphs
  and the bar under them already name the copies

![Two graphs over one bar. The bar shows HG01978#2 along its 116 kb in
blue, under a bracket for each C4 copy, labelled with its length: copy 1
orange from 8.5 to 41 kb, 31.5 kb; copy 2 indigo to 74 kb, 32.6 kb; and
copy 3 olive to 107 kb, 29.1 kb. Left, titled Minigraph-Cactus lays the
three copies out in a line, the HPRC walk file’s C4 with GRCh38 in grey:
copy 1 is an orange loop below GRCh38’s path at the left, copy 2 starts
indigo on the loop’s last stretch and runs along GRCh38’s line past C4A,
and copy 3 runs olive on along it past C4B to the right, with arrowheads
pointing the way the walk runs. Right, titled syng folds them onto one
ring, the impg syng graph: orange, indigo and olive threads run side by
side round one ring, with C4A and C4B named at its left where a small
loop leaves it, each thread labelled with its copy, and the walk’s
flanks leave the ring in blue](gallery/c4_two_graphs.png)

Two graphs over one bar. The bar shows HG01978#2 along its 116 kb in
blue, under a bracket for each C4 copy, labelled with its length: copy 1
orange from 8.5 to 41 kb, 31.5 kb; copy 2 indigo to 74 kb, 32.6 kb; and
copy 3 olive to 107 kb, 29.1 kb. Left, titled Minigraph-Cactus lays the
three copies out in a line, the HPRC walk file’s C4 with GRCh38 in grey:
copy 1 is an orange loop below GRCh38’s path at the left, copy 2 starts
indigo on the loop’s last stretch and runs along GRCh38’s line past C4A,
and copy 3 runs olive on along it past C4B to the right, with arrowheads
pointing the way the walk runs. Right, titled syng folds them onto one
ring, the impg syng graph: orange, indigo and olive threads run side by
side round one ring, with C4A and C4B named at its left where a small
loop leaves it, each thread labelled with its copy, and the walk’s
flanks leave the ring in blue

``` r

library(ggbandage)
library(ggplot2)
library(patchwork)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"
syng <- "https://raw.githubusercontent.com/GMOD/jbrowse-plugin-graphgenomeviewer/main/test_data/syng/c4.syng.gfa.gz"

c4 <- "chr6:31,972,047-32,055,647"
hap <- "HG01978#2"
lift <- function(reference, passes) {
  list(
    list(name = reference, encoding = list(color = list(field = "walk", scale = list(scheme = "grey")))),
    list(name = hap, encoding = list(color = list(field = "pass")), passes = passes)
  )
}
c4_genes <- list(data = list(url = genes, names = c("C4A", "C4B")))
named <- data.frame(pass = 0:2, name = paste("copy", 1:3))
sy <- bandage_layout(syng, walks = lift("grch38", named), genes = c4_genes, width = 550, height = 500)
mc_steps <- bandage_walk_steps(walks, c4, haplotypes = hap)
mc_bp <- max(mc_steps$end[startsWith(mc_steps$walk, paste0(hap, "#"))])
flank <- (mc_bp - with(sy$keys[sy$keys$walk == hap, ], end - start)) / 2
copies <- data.frame(sy$passes[c("start", "end")] + flank, name = named$name)
mc <- bandage_layout(walks, region = c4, haplotypes = hap, walks = lift("GRCh38", copies), genes = c4_genes, width = 720, height = 500)
drawn <- function(g, title) {
  g$exons <- g$exons[0, ]
  autoplot(g) + guides(bandage_keys = "none") + ggtitle(title)
}
graphs <- drawn(mc, "Minigraph-Cactus lays the three copies out in a line") | drawn(sy, "syng folds them onto one ring")
(graphs + plot_layout(widths = c(1.3, 1))) / bandage_pass_bar(sy) + plot_layout(heights = c(6, 0.8))
```

## Core, shell and cloud at GSTM1

`chr1:109,665,000-109,715,000`

- Pangenome studies call sequence core when nearly every genome has it,
  shell when some do and cloud when few do. The snippet classes each
  node by `frequency`, the share of haplotypes through it
- Cloud sequence makes up 9% of the bp, most of it the small orange loop
  off the second loop; the rest is small variants, too short to see at
  this size
- `sites = list(small = list(show = TRUE))` draws every node, so the bar
  counts the bp of the small variants a default layout leaves out
- The labels give the share of haplotypes on each route: 16% walk
  GRCh38’s GSTM1 loop and 84% the grey edge past it. Most of the 19% on
  the second loop reach it by the grey edge, and the rest of the grey
  edge’s haplotypes walk neither loop
- The second loop is GSTM1 too, so the 84% are not haplotypes without
  the gene. minimap2 finds GSTM1 at 97% identity or more in the GenBank
  sequence of 155 of 458 haplotypes, 34%. The graph draws 71 of them on
  GRCh38’s loop and 84 on the second, because Minigraph-Cactus did not
  align those copies to GRCh38’s
- The grey edge’s share is its `haplotypes` in `g$edges` over the most
  haplotypes through any node, all 464
- An edge skips when it jumps over part of the reference’s path, so
  which edges skip depends on the reference. GRCh38 walks the GSTM1
  loop, which most haplotypes skip by the grey edge, and against a
  reference without GSTM1 the grey edge would be the common route and
  the GSTM1 loop an insertion

![The GSTM1 locus cut from the walk file with all HPRC haplotypes,
force-directed, each node coloured by the share of haplotypes through
it: core, 95% or more, charcoal; shell, 5 to 95%, blue; cloud, under 5%,
orange. A pale green band under the nodes marks GRCh38’s path, from
GSTM4 and GSTM2 round the GSTM1 loop to GSTM5. Gold rings mark the
genes’ exons along it, and GSTM4 and GSTM5 run on past the window.
GSTM4, GSTM2 and GSTM5 run as thick charcoal strands. GSTM1’s loop,
labelled 16%, and the non-reference loop beside it, labelled 19%, are
blue shell, and a small orange loop hangs off the second. A dotted light
grey edge off the green band skips GSTM1’s loop, lands where the second
loop hangs, and is labelled 84%. The caption says the percentages are
shares of HPRC haplotypes on each route, that the 19% loop holds GSTM1
too, unaligned to GRCh38’s, and that the dotted grey edge skips part of
GRCh38’s path, and a bar below splits the graph’s bp into 43% core, 34
kb, 47% shell, 37 kb, and 9% cloud, 7 kb](gallery/gstm1_core.png)

The GSTM1 locus cut from the walk file with all HPRC haplotypes,
force-directed, each node coloured by the share of haplotypes through
it: core, 95% or more, charcoal; shell, 5 to 95%, blue; cloud, under 5%,
orange. A pale green band under the nodes marks GRCh38’s path, from
GSTM4 and GSTM2 round the GSTM1 loop to GSTM5. Gold rings mark the
genes’ exons along it, and GSTM4 and GSTM5 run on past the window.
GSTM4, GSTM2 and GSTM5 run as thick charcoal strands. GSTM1’s loop,
labelled 16%, and the non-reference loop beside it, labelled 19%, are
blue shell, and a small orange loop hangs off the second. A dotted light
grey edge off the green band skips GSTM1’s loop, lands where the second
loop hangs, and is labelled 84%. The caption says the percentages are
shares of HPRC haplotypes on each route, that the 19% loop holds GSTM1
too, unaligned to GRCh38’s, and that the dotted grey edge skips part of
GRCh38’s path, and a bar below splits the graph’s bp into 43% core, 34
kb, 47% shell, 37 kb, and 9% cloud, 7 kb

``` r

library(ggbandage)
library(ggplot2)
library(patchwork)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

gstm1 <- "chr1:109,665,000-109,715,000"
g <- bandage_layout(walks, region = gstm1, genes = genes, layout = list(mode = "force", engine = "fmmm"), sites = list(small = list(show = TRUE)), width = 730, height = 340)
classes <- c("cloud, under 5%" = "#e8a33d", "shell, 5 to 95%" = "#3b8bc2", "core, 95% or more" = "grey25")
share <- function(frequency) cut(frequency, c(-Inf, 0.05, 0.95, Inf), labels = names(classes))
nodes <- g$nodes[!duplicated(g$nodes$name), ]
bp <- aggregate(length ~ class, transform(nodes, class = share(frequency)), sum)
loops <- g$nodes[g$nodes$frequency > 0.05 & g$nodes$frequency < 0.5 & g$nodes$length > 400, ]
loops <- loops[!duplicated(loops$depth), ]
skip <- g$edges[g$edges$deletion, ]
reach <- tapply(abs(skip$x1 - skip$x0) + abs(skip$y1 - skip$y0), skip$edge, sum)
gap <- skip[skip$edge == names(which.max(reach)), ]
gap <- gap[ceiling(nrow(gap) / 2), ]
gap$share <- gap$haplotypes / max(g$nodes$haplotypes)
graph <- ggplot(g) +
  geom_path(aes(x, y, group = interaction(node, stroke)), data = g$nodes[g$nodes$backbone, ], colour = "#cfe8c6", linewidth = 6, lineend = "round") +
  geom_bandage_edges(aes(colour = I("grey80")), over_nodes = FALSE) +
  geom_bandage_nodes(aes(colour = share(frequency))) +
  geom_bandage_edges(aes(colour = I("grey80")), over_nodes = TRUE) +
  geom_bandage_genes() +
  geom_label(aes(x, y, label = scales::percent(frequency, 1)), data = loops, size = 3.2, fill = "white", linewidth = 0) +
  geom_label(aes(x0, y0, label = scales::percent(share, 1)), data = gap, size = 3.2, fill = "white", linewidth = 0, vjust = 1.4) +
  scale_colour_manual("share of HPRC haplotypes", values = classes, guide = guide_legend(order = 1)) +
  labs(caption = "Percentages are shares of HPRC haplotypes on each route. The 19% loop holds GSTM1 too, unaligned to GRCh38's.\nThe pale green band is GRCh38's path, and the dotted grey edge skips part of it") +
  coord_fixed(xlim = g$pane$x, ylim = g$pane$y, expand = FALSE) +
  theme_void() +
  theme(legend.position = "top", plot.caption = element_text(hjust = 0.5, size = 10))
split <- ggplot(bp, aes(length / sum(length), "", fill = class)) +
  geom_col(width = 0.6) +
  geom_text(
    aes(label = sprintf("%s\n%.0f kb", scales::percent(length / sum(length), 1), length / 1000)),
    position = position_stack(vjust = 0.5), colour = "white", size = 3, lineheight = 0.9
  ) +
  scale_fill_manual(values = classes, guide = "none") +
  scale_x_continuous(labels = scales::label_percent(), expand = c(0, 0)) +
  labs(x = "share of the graph's bp", y = NULL) +
  theme_minimal(10) +
  theme(panel.grid = element_blank())
graph / split + plot_layout(heights = c(5, 1))
```

## More examples

Narrower cases, and other ways to draw the same loci.

### Loops in six yeast strains, each in its strain’s colour

`S. cerevisiae chrI, CKB 140-172 kb`

The graph is 140 to 172 kb of CKB’s chromosome I and the six strains
with insertions there, cut from the Minigraph-Cactus build of 15 strains
in [Zenodo record 10932490](https://zenodo.org/records/10932490).
`scripts/build-yeast-chr1.sh` names each walk by its strain code, cuts
the graph, and ships it in `inst/extdata`.

- `color = list(field = "sample")` colours a node by the one sample
  whose walks step on it. The domain leaves out CKB, so the few hundred
  bases only CKB has draw grey, as `other`, with the sequence several
  strains share
- `labels = list(loops = list(field = "sample"))` writes on each loop
  the strains whose walk steps on exactly its nodes, in the colour their
  nodes take. The `+1 similar` on CMF’s loop is CLL’s 12.1 kb insertion,
  drawn merged into it
- ASN, CLL and CMF take 12.1 to 13.5 kb in place of 6.7 kb of CKB that
  ALI, ASB and CNT keep, and share 5.8 kb of it
- ASB’s 12.5 kb and ASN’s 12.2 kb hold a stretch that aligns with 5.5 to
  5.8 kb of S288C’s 5.9 kb Ty1 retrotransposon YARCTy1-1, at 92 to 97%
  identity. ALI’s 5.6 kb and CNT’s 5.7 kb insertions align end to end
  with each other at 97%, and with Ty1 over about 2 kb (minimap2
  `-x asm20`)

![Force-directed Minigraph-Cactus graph of 32 kb of yeast chromosome I
in CKB and six other strains, drawn to scale along CKB. Nodes only one
strain steps on take that strain’s colour, and the rest are grey. On the
left two loops leave CKB’s path at one point, ASB’s in yellow, labelled
adds 12.5 kb, and ALI’s in red, adds 5.6 kb. On the right CNT’s loop is
magenta, adds 5.7 kb, and CKB’s path splits into an upper arc, with a
small loop of ASB’s on it in yellow, and a lower arc that ASN, CLL and
CMF take in its place, green where only ASN steps on it, labelled ASN,
6.7 kb replaced by 12.2 kb, and CMF +1 similar, 6.7 to 9 kb replaced by
12.1 to 13.5 kb. Two long nodes of the lower arc have their lengths, 6.1
and 3.1 kb. Each strain’s label is in its
colour](gallery/yeast_loops.png)

Force-directed Minigraph-Cactus graph of 32 kb of yeast chromosome I in
CKB and six other strains, drawn to scale along CKB. Nodes only one
strain steps on take that strain’s colour, and the rest are grey. On the
left two loops leave CKB’s path at one point, ASB’s in yellow, labelled
adds 12.5 kb, and ALI’s in red, adds 5.6 kb. On the right CNT’s loop is
magenta, adds 5.7 kb, and CKB’s path splits into an upper arc, with a
small loop of ASB’s on it in yellow, and a lower arc that ASN, CLL and
CMF take in its place, green where only ASN steps on it, labelled ASN,
6.7 kb replaced by 12.2 kb, and CMF +1 similar, 6.7 to 9 kb replaced by
12.1 to 13.5 kb. Two long nodes of the lower arc have their lengths, 6.1
and 3.1 kb. Each strain’s label is in its colour

``` r

library(ggbandage)

yeast <- system.file("extdata", "yeast-chr1-insertions.gfa.gz", package = "ggbandage")
strains <- c("ALI", "ASB", "ASN", "CLL", "CMF", "CNT")
by_strain <- list(field = "sample", scale = list(domain = strains, unknown = "#a3a3a3"))
g <- bandage_layout(
  yeast, data = list(reference = "CKB"), layout = list(mode = "force", engine = "fmmm"),
  nodes = list(encoding = list(color = by_strain, strokeWidth = list(value = 4))),
  labels = list(loops = list(field = "sample")), width = 800, height = 460
)
autoplot(g)
```

### C4 copies as threads round an impg syng graph

`chr6:31,972,047-32,055,647`

[impg](https://github.com/pangenome/impg) builds a
[syng](https://github.com/richarddurbin/syng) graph of C4 from 90
haplotypes with no alignment step;
[build.sh](https://github.com/GMOD/jbrowse-plugin-graphgenomeviewer/blob/main/test_data/syng/build.sh)
in jbrowse-plugin-graphgenomeviewer cuts it from odgi’s C4 test
haplotypes.

- The ring holds every C4 copy’s sequence once, so a walk with more
  copies goes round it more often. The layout draws a thread for each
  pass, two for grch38 and three for HG01978, whose third pass is its
  extra copy
- HG01978 is 33 kb longer than grch38 in the key, the length of that
  copy
- The layout shades each walk light to dark along its length, so a
  darker thread is a later pass round the ring
- The loop at the left is the HERV-K in C4’s intron 9, which makes a C4
  long. GRCh38’s C4A and C4B both contain it, and both of HG01952#1’s
  copies lack it

![The syng graph of C4 with three walks lifted together, each shaded
light to dark along its own length, grch38#chr6 grey, HG01978#2 cyan to
blue and HG01952#1 peach to rust, and a thread for every pass through a
node: round the ring, inside out, grch38#chr6 draws two threads,
HG01978#2 three, its extra C4 copy, and HG01952#1 two, each pass darker
than the one before. Grey and blue threads run round the HERV-K loop at
the left, and the orange ones cut across it. The key gives each walk’s
length: grch38#chr6 83.6 kb, HG01978#2 116 kb and HG01952#1 70.9
kb](gallery/syng_overlay.png)

The syng graph of C4 with three walks lifted together, each shaded light
to dark along its own length, grch38#chr6 grey, HG01978#2 cyan to blue
and HG01952#1 peach to rust, and a thread for every pass through a node:
round the ring, inside out, grch38#chr6 draws two threads, HG01978#2
three, its extra C4 copy, and HG01952#1 two, each pass darker than the
one before. Grey and blue threads run round the HERV-K loop at the left,
and the orange ones cut across it. The key gives each walk’s length:
grch38#chr6 83.6 kb, HG01978#2 116 kb and HG01952#1 70.9 kb

``` r

library(ggbandage)

syng <- "https://raw.githubusercontent.com/GMOD/jbrowse-plugin-graphgenomeviewer/main/test_data/syng/c4.syng.gfa.gz"

haps <- c("HG01978#2", "HG01952#1")
schemes <- c(grch38 = "grey", "HG01978#2" = "blue", "HG01952#1" = "orange")
progress <- lapply(names(schemes), function(w) list(name = w, encoding = list(color = list(field = "progress", scale = list(scheme = schemes[[w]])))))
g <- bandage_layout(syng, walks = progress, width = 750, height = 550)
autoplot(g)
```

### C4 copy number as counts of threads

`chr6:31,972,047-32,055,647`

- A walk’s count of threads round the ring is its count of C4 copies:
  one for HG00438#2, two for grch38 and HG01952#1, and three for
  HG01978#2 and HG02622#1
- A thread that goes round the loop at the left is a long C4, one with
  the HERV-K insertion. All three of HG01978#2’s copies are long, and
  one of HG02622#1’s three, so HG02622#1 is 13 kb shorter across the
  region than HG01978#2, with the same count of threads
- Both of HG01952#1’s copies are short, so it is 13 kb shorter than
  grch38, whose two copies are long. Each 13 kb difference is two HERV-K
  insertions

![The syng graph of C4 with five walks lifted, each in one colour, and a
thread for every pass through a node: round the ring, inside out,
grch38#chr6 draws two grey threads, HG01978#2 three blue, HG02622#1
three purple, HG00438#2 one green and HG01952#1 two orange, eleven in
all. Seven of them go round the HERV-K loop at the left: both grey
innermost, then all three blue, one purple and the green outermost. The
other two purple threads and both orange ones pass the loop by. Across
the region grch38#chr6 has 84 kb, HG01978#2 116 kb, HG02622#1 104 kb,
HG01952#1 71 kb and HG00438#2 51 kb](gallery/syng_copies.png)

The syng graph of C4 with five walks lifted, each in one colour, and a
thread for every pass through a node: round the ring, inside out,
grch38#chr6 draws two grey threads, HG01978#2 three blue, HG02622#1
three purple, HG00438#2 one green and HG01952#1 two orange, eleven in
all. Seven of them go round the HERV-K loop at the left: both grey
innermost, then all three blue, one purple and the green outermost. The
other two purple threads and both orange ones pass the loop by. Across
the region grch38#chr6 has 84 kb, HG01978#2 116 kb, HG02622#1 104 kb,
HG01952#1 71 kb and HG00438#2 51 kb

``` r

library(ggbandage)

syng <- "https://raw.githubusercontent.com/GMOD/jbrowse-plugin-graphgenomeviewer/main/test_data/syng/c4.syng.gfa.gz"

haps <- c("HG01978#2", "HG02622#1", "HG00438#2", "HG01952#1")
schemes <- c(grch38 = "grey", setNames(c("blue", "purple", "green", "orange"), haps))
lifted <- lapply(names(schemes), function(w) list(name = w, encoding = list(color = list(field = "walk", scale = list(scheme = schemes[[w]])))))
g <- bandage_layout(syng, walks = lifted, width = 750, height = 550)
autoplot(g)
```

### Your own colours: GSTM1 and the edge most haplotypes take past it

`chr1:109,665,000-109,715,000`

- Colour and width both show `frequency`, the share of the cut’s
  haplotypes through a node: `depth` over the haplotype count.
- Of 465 walks, 71 run GRCh38’s GSTM1, 84 the non-reference loop after
  it and 2 both. The 84 reach the loop by the grey edge past GRCh38’s
  GSTM1, and the other 308 take that edge and walk neither.
- The loop is GSTM1 too, a copy the graph did not align to GRCh38’s:
  every haplotype on it has the gene by alignment of its GenBank
  sequence, and is 18 kb longer across the region than one that walks
  neither.
- The snippet draws the edges that skip GRCh38 sequence after the nodes,
  as
  [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
  does, so none hides under the nodes it skips.

![The GSTM1 locus cut from the walk file with all HPRC haplotypes,
force-directed and drawn with plain ggplot2 layers: light grey edges,
exons outlined in gold, and each node coloured and sized by the share of
haplotypes through it. GSTM4, GSTM2 and GSTM5 run as thick black strands
that nearly every haplotype walks. GSTM1 lies between them as a thin
pale strand labelled 16%, a pale loop of non-reference sequence labelled
19% hangs after it with a smaller, paler one beside it, and most
haplotypes take the dotted light grey edge that arches over GSTM1 and
lands where the loop hangs. A caption says that edge skips GRCh38’s
GSTM1 and that the 19% loop holds GSTM1 too.](gallery/own_colours.png)

The GSTM1 locus cut from the walk file with all HPRC haplotypes,
force-directed and drawn with plain ggplot2 layers: light grey edges,
exons outlined in gold, and each node coloured and sized by the share of
haplotypes through it. GSTM4, GSTM2 and GSTM5 run as thick black strands
that nearly every haplotype walks. GSTM1 lies between them as a thin
pale strand labelled 16%, a pale loop of non-reference sequence labelled
19% hangs after it with a smaller, paler one beside it, and most
haplotypes take the dotted light grey edge that arches over GSTM1 and
lands where the loop hangs. A caption says that edge skips GRCh38’s
GSTM1 and that the 19% loop holds GSTM1 too.

``` r

library(ggbandage)
library(ggplot2)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

gstm1 <- "chr1:109,665,000-109,715,000"
g <- bandage_layout(walks, region = gstm1, genes = genes, width = 670, height = 380)
loops <- g$nodes[g$nodes$frequency > 0.05 & g$nodes$frequency < 0.5 & g$nodes$length > 400, ]
loops <- loops[!duplicated(loops$depth), ]
share <- "share of HPRC haplotypes"
ggplot(g) +
  geom_bandage_edges(aes(colour = I("grey80")), over_nodes = FALSE) +
  geom_bandage_nodes(aes(colour = frequency, linewidth = frequency)) +
  geom_bandage_edges(aes(colour = I("grey80")), over_nodes = TRUE) +
  geom_bandage_genes() +
  geom_label(aes(x, y, label = scales::percent(frequency, 1)), data = loops, size = 3, fill = "white", linewidth = 0) +
  scale_colour_viridis_c(share, option = "mako", direction = -1, end = 0.9, labels = scales::label_percent()) +
  scale_linewidth(share, range = c(0.4, 3.5), labels = scales::label_percent()) +
  guides(colour = guide_legend(order = 1), linewidth = guide_legend(order = 1)) +
  labs(caption = "The dotted grey edge over the middle skips GRCh38's GSTM1. The 19% loop holds GSTM1 too") +
  coord_fixed(xlim = g$pane$x, ylim = g$pane$y, expand = FALSE) +
  theme_void() +
  theme(legend.position = "bottom", legend.title = element_text(size = 9), plot.caption = element_text(hjust = 0.5))
```

### LPA’s KIV-2 repeat, a panel per walk

`chr6:160,616,004-160,646,753`

![Force-directed layout of the KIV-2 array cut from the walk file for
HG00097, GRCh38 and HG00097 each lifted in a separate panel and shaded
yellow to red along its length: HG00097 walks one loop of sequence
GRCh38 does not have, drawn faded in GRCh38’s panel. The panel titles
give GRCh38 30.8 kb and HG00097 52.9 kb, each walk’s stretch across the
region, which the shading runs over, and a key below the panels names
the shading, the faded nodes and the node thickness, and counts the
small sites it leaves out](gallery/kiv2_walks.png)

Force-directed layout of the KIV-2 array cut from the walk file for
HG00097, GRCh38 and HG00097 each lifted in a separate panel and shaded
yellow to red along its length: HG00097 walks one loop of sequence
GRCh38 does not have, drawn faded in GRCh38’s panel. The panel titles
give GRCh38 30.8 kb and HG00097 52.9 kb, each walk’s stretch across the
region, which the shading runs over, and a key below the panels names
the shading, the faded nodes and the node thickness, and counts the
small sites it leaves out

``` r

library(ggbandage)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
kiv2 <- "chr6:160,616,004-160,646,753"

g <- bandage_layout(
  walks,
  region = kiv2, haplotypes = "HG00097#1", context = 30000,
  walks = c("GRCh38", "HG00097#1"),
  facet = "walk", ncol = 2, width = 460, height = 210
)
autoplot(g)
```

### KIV-2 from the segment index, with LPA’s exons

`chr6:160,616,004-160,646,753`

![Force-directed layout of the KIV-2 array from the hosted index, GRCh38
coloured by position from red at the left to magenta at the right, LPA’s
exons outlined in gold: GRCh38 runs level in short coloured stretches,
and non-reference nodes hang below in charcoal loops of 11.1, 22.2 and
68.4 kb, the longest with a second 11.1 kb loop on its side. Thin links
join the longest loop to GRCh38 at several places, and a dotted black
edge labelled skips 22.2 kb arches from the orange stretch to the
blue](gallery/kiv2_exons.png)

Force-directed layout of the KIV-2 array from the hosted index, GRCh38
coloured by position from red at the left to magenta at the right, LPA’s
exons outlined in gold: GRCh38 runs level in short coloured stretches,
and non-reference nodes hang below in charcoal loops of 11.1, 22.2 and
68.4 kb, the longest with a second 11.1 kb loop on its side. Thin links
join the longest loop to GRCh38 at several places, and a dotted black
edge labelled skips 22.2 kb arches from the orange stretch to the blue

``` r

library(ggbandage)

index <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38.anchored.graph.bed.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"
kiv2 <- "chr6:160,616,004-160,646,753"

g <- bandage_layout(index, region = kiv2, genes = genes, width = 840, height = 400)
autoplot(g)
```

### C4A and C4B force-directed, with their genes

`chr6:31,978,000-32,040,000`

![Force-directed layout of the complement C4 genes in the MHC from the
hosted index, GRCh38 coloured by position, the exons of C4A and C4B
outlined in gold and the genes named from C2 at the left to TNXB at the
right: GRCh38 runs level through C4A, CYP21A1P, TNXA and C4B to CYP21A2,
a dotted black edge labelled skips 32.7 kb arches from inside C4A to
inside C4B, over one module of C4, CYP21A1P and TNXA, and non-reference
sequence hangs in two charcoal loops, one before C4A and one before C4B,
each under a short dotted edge of its own](gallery/c4_genes.png)

Force-directed layout of the complement C4 genes in the MHC from the
hosted index, GRCh38 coloured by position, the exons of C4A and C4B
outlined in gold and the genes named from C2 at the left to TNXB at the
right: GRCh38 runs level through C4A, CYP21A1P, TNXA and C4B to CYP21A2,
a dotted black edge labelled skips 32.7 kb arches from inside C4A to
inside C4B, over one module of C4, CYP21A1P and TNXA, and non-reference
sequence hangs in two charcoal loops, one before C4A and one before C4B,
each under a short dotted edge of its own

``` r

library(ggbandage)

index <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38.anchored.graph.bed.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

g <- bandage_layout(
  index,
  region = "chr6:31,978,000-32,040,000", genes = genes, width = 840, height = 400
)
g$exons <- g$exons[g$exons$gene %in% c("C4A", "C4B"), ]
autoplot(g)
```

### UGT2B17’s deletion, each node as wide as its frequency

`chr4:68,500,000-68,680,000`

- Nearly every haplotype walks the flanks, which draw full width. Half
  the haplotypes lack UGT2B17, so it draws half as wide, and the dotted
  grey edge past it is the other half’s route. A link is 1 px wide,
  however many take it.
- [`vcf_frequencies()`](https://gmod.org/ggbandage/reference/vcf_frequencies.md)
  reads the same widths from a VCF’s `AT` allele paths: HPRC’s own
  `hprc-v2.1-mc-grch38.raw.vcf.gz`, or a cohort genotyped with
  `vg call`. Pass its table to `bandage_layout(frequencies = )`.

![Force-directed UGT2B17 locus cut from the walk file with all 464
haplotypes, GRCh38 coloured by position and each node drawn as wide as
the share of haplotypes that pass it: the flank through UGT2B15 at the
right draws full width, the stretch through UGT2B17 half width, and a
dotted grey edge arches over it, labelled skips 117 kb, from the red
where the stretch starts to the blue where the flank begins, skipping
it. The key’s last line counts the smaller sites left out. A caption
under the graph gives 51% of haplotypes walking through UGT2B17 and 49%
taking the grey edge, and the key gives node widths from 10% to 100% of
haplotypes](gallery/ugt2b17_frequency.png)

Force-directed UGT2B17 locus cut from the walk file with all 464
haplotypes, GRCh38 coloured by position and each node drawn as wide as
the share of haplotypes that pass it: the flank through UGT2B15 at the
right draws full width, the stretch through UGT2B17 half width, and a
dotted grey edge arches over it, labelled skips 117 kb, from the red
where the stretch starts to the blue where the flank begins, skipping
it. The key’s last line counts the smaller sites left out. A caption
under the graph gives 51% of haplotypes walking through UGT2B17 and 49%
taking the grey edge, and the key gives node widths from 10% to 100% of
haplotypes

``` r

library(ggbandage)
library(ggplot2)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

ugt2b17 <- "chr4:68,500,000-68,680,000"
by_share <- list(strokeWidth = list(field = "frequency", scale = list(range = c(0.5, 30))))
g <- bandage_layout(walks, region = ugt2b17, genes = genes, nodes = list(encoding = by_share), width = 740, height = 340)
share <- median(g$nodes$frequency[g$nodes$node %in% g$exons$node[g$exons$gene == "UGT2B17"]])
autoplot(g) +
  labs(caption = sprintf("%s of haplotypes walk through UGT2B17, and %s take the grey edge past it", scales::percent(share), scales::percent(1 - share))) +
  theme(plot.caption = element_text(size = 10, hjust = 0.5))
```
