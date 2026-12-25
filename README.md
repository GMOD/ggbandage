# ggbandage

R ggplot2 style plotting of [Bandage](https://github.com/rrwick/Bandage), the
assembly graph viewer by Ryan Wick and colleagues
([Wick et al. 2015](https://doi.org/10.1093/bioinformatics/btv383)).

- The layouts come from
  [`@jbrowse/bandage-core`](https://github.com/GMOD/bandage-core), the engine
  behind panbandage and the JBrowse graph genome viewer
- Figures are ordinary ggplot2 plots, so scales, themes, `patchwork` and vector
  output work as usual
- ggbandage is a [GMOD](https://gmod.org) project, like
  [JBrowse](https://jbrowse.org)

The package is not on CRAN yet, so install it from GitHub:

```r
pak::pak("GMOD/ggbandage")
```

## Usage

```r
library(ggbandage)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
kiv2 <- "chr6:160,616,004-160,646,753"

g <- bandage_layout(
  walks,
  region = kiv2, haplotypes = "HG00097#1",
  walks = c("GRCh38", "HG00097#1"),
  facet = "walk", ncol = 2
)
autoplot(g)
```

![GRCh38 and HG00097#1 at LPA's KIV-2 repeat, a panel each, shaded yellow to red along each walk: HG00097#1 walks a 22 kb loop that GRCh38 skips](https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/kiv2_walks.png)

- `bandage_layout()` lays the graph out as Bandage does and returns its nodes,
  edges and walks as data frames, which `autoplot()` draws
- `walks` draws each named walk along its path, shaded from start to end
- `facet = "walk"` puts each walk in a separate panel

## Genes

`genes` takes a GFF3, GTF or BED file of the reference's genes. The figure then
outlines each exon in gold on the reference nodes that hold it and names each
gene:

```r
index <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38.anchored.graph.bed.gz"
genes <- "https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz"

g <- bandage_layout(
  index,
  region = "chr6:31,978,000-32,040,000", genes = genes, width = 840, height = 400
)
autoplot(g)
```

![The complement C4 region as a force-directed graph, GRCh38 coloured by position with the exons of C4A and C4B outlined in gold and its genes named from C2 to TNXB: a black edge runs from C4A to C4B past the sequence between them](https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/c4_genes.png)

`bandage_walk_rows()` takes the same file and draws a box round each gene on the
reference's row. [Genes](https://gmod.org/ggbandage/articles/genes.html) covers
the file, contig names, choosing and restyling genes, and the limitations.

## Gallery

<!-- gallery -->
<table>
<tr><td width="25%"><a href="https://gmod.org/ggbandage/articles/gallery.html#cfhr3-and-cfhr1-deleted-in-one-haplotype"><img src="https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/cfh_overlay.png" alt="Force-directed CFH locus with GRCh38, HG00097 and HG02055 lifted together, each shaded along its own length: GRCh38 grey, HG00097 cyan to blue and HG02055 pink to plum. GRCh38 and HG00097 run the loop through CFHR3 and CFHR1, and HG02055 alone takes the edge that skips both genes, its lane narrowing to a thin arc along that edge, which the key gives as skipping part of GRCh38 chr1. Walk rows below, each on its walk's ramp, give the lengths, GRCh38 and HG00097 260 kb and HG02055 175 kb, and the ribbons from HG00097 down to HG02055 break across the 85 kb HG02055 lacks" width="100%"></a><br>CFHR3 and CFHR1 deleted in one haplotype</td><td width="25%"><a href="https://gmod.org/ggbandage/articles/gallery.html#kiv-2-repeats-from-6-to-31"><img src="https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/kiv2_rows.png" alt="Eight rows at the KIV-2 repeat of the LPA gene, all at one scale, each repeat an arrow: GRCh38 has 6, and the haplotypes below have 10, 13, 16, 20, 25, 29 and 31. The last repeat of every row is green, for the third kind, and nearly all others are blue, for the first. GRCh38 and HG00097#1 have one orange repeat, of the second kind, and HG01167#1 has nine, most of them at the start of its array. Pink ribbons join the sequence on either side of the array from row to row, and a grey one joins the arrays whole" width="100%"></a><br>KIV-2 repeats, from 6 to 31</td><td width="25%"><a href="https://gmod.org/ggbandage/articles/gallery.html#amylase-haplotypes-with-one-to-seven-copies-of-amy1"><img src="https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/amylase_rows.png" alt="Six rows at the amylase genes, all at one scale, each gene a named arrow on the haplotype's own sequence. AMY1 has 3 copies in GRCh38, 7 in HG00329#1, 2 in HG00097#1, 1 in HG00639#2, 2 in HG02668#2 and 3 in HG02145#1. HG02668#2 and HG02145#1 repeat AMY2B, AMY2A and AMY1 together, two and three times over, and HG00097#1 has no whole AMY2A. Some copies of AMY1 in GRCh38, HG00329#1 and HG00097#1 point left. Ribbons join each row to the row above: pink where two stretches match each other best, lavender where another place matches as well, and crossed where one row has the stretch reversed" width="100%"></a><br>Amylase haplotypes with one to seven copies of AMY1</td><td width="25%"><a href="https://gmod.org/ggbandage/articles/gallery.html#cyp2d6-deletion-as-a-black-edge-past-the-gene"><img src="https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/cyp2d6_deletion.png" alt="Force-directed layout of CYP2D6 from the hosted index, GRCh38 coloured by position from red at the upper left to magenta at CYP2D7, exons outlined in gold: GRCh38 runs down the left past NDUFA6-DT, through CYP2D6 along the bottom and up to CYP2D7 at the top, and a black edge labelled 12.2 kb arches from before CYP2D6 to after it, the route of haplotypes that skip the gene. A shorter black edge before NDUFA6-DT skips a short stretch of GRCh38, and non-reference sequence hangs in charcoal loops, one below the reference at the left and several off it at the right" width="100%"></a><br>CYP2D6 deletion as a black edge past the gene</td></tr>
<tr><td width="25%"><a href="https://gmod.org/ggbandage/articles/gallery.html#kiv-2-expansions-as-loops-off-grch38"><img src="https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/kiv2_overlay.png" alt="Force-directed KIV-2 array with GRCh38, HG00133 and HG00097 lifted together, each shaded along its own length from light to mid-tone: GRCh38 grey, HG00133 cyan to blue and HG00097 yellow to red-orange. GRCh38 runs right and then turns up, and where walks share nodes their lanes run side by side. HG00133 and HG00097 share one small round loop at the turn, with a boxed letter A on it, the nodes of block A. Of the three walks shown, only HG00133 runs the long loop at the lower right and the tiny loop half way along the first stretch, sequence GRCh38 and HG00097 lack. Minigraph-Cactus stores copies beyond GRCh38's as new sequence rather than as extra turns round one copy, so the expansion shows in the loops' length and in the rows below, not in the number of loops. Walk rows below, each on its walk's ramp under a grey strip where it runs on the GRCh38 path, give the lengths: GRCh38 31 kb, HG00133 164 kb and HG00097 53 kb, with block A outlined in both" width="100%"></a><br>KIV-2 expansions as loops off GRCh38</td><td width="25%"><a href="https://gmod.org/ggbandage/articles/gallery.html#rhd-deletion-and-duplication-in-an-impg-syng-graph"><img src="https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/syng_rhd.png" alt="Force-directed syng graph of RHD with RHD, TMEM50A and RHCE labelled and three walks lifted: grch38 in dark grey, HG01106#1 in blue and HG01258#2 in purple. Round the loop at the top, labelled RHD, run one grey grch38 thread and two blue HG01106#1 threads side by side, since HG01106#1 goes round that loop twice. HG01258#2 skips the RHD loop and runs down past TMEM50A and round to RHCE. Walk rows below give grch38 202 kb, HG01106#1 272 kb (+69 kb) and HG01258#2 132 kb (−70 kb)" width="100%"></a><br>RHD deletion and duplication in an impg syng graph</td><td width="25%"><a href="https://gmod.org/ggbandage/articles/gallery.html#c4-in-two-graph-builders-the-same-haplotype-in-each"><img src="https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/c4_two_graphs.png" alt="Two graphs over one bar. The bar shows HG01978#2 along its 116 kb in blue, under a bracket for each C4 copy, labelled with its length: copy 1 orange from 8.5 to 41 kb, 31.5 kb; copy 2 indigo to 74 kb, 32.6 kb; and copy 3 olive to 107 kb, 29.1 kb. Left, titled Minigraph-Cactus lays the three copies out in a line, the HPRC walk file's C4 with GRCh38 in grey: copy 1 is an orange loop below GRCh38's path at the left, copy 2 starts indigo on the loop's last stretch and runs along GRCh38's line past C4A, and copy 3 runs olive on along it past C4B to the right, with arrowheads pointing the way the walk runs. Right, titled syng folds them onto one ring, the impg syng graph: orange, indigo and olive threads run side by side round one ring, with C4A and C4B named at its left where a small loop leaves it, each thread labelled with its copy, and the walk's flanks leave the ring in blue" width="100%"></a><br>C4 in two graph builders, the same haplotype in each</td><td width="25%"><a href="https://gmod.org/ggbandage/articles/gallery.html#core-shell-and-cloud-at-gstm1"><img src="https://raw.githubusercontent.com/GMOD/ggbandage/main/vignettes/articles/gallery/gstm1_core.png" alt="The GSTM1 locus cut from the walk file with all HPRC haplotypes, force-directed, each node coloured by the share of haplotypes through it: core, 95% or more, charcoal; shell, 5 to 95%, blue; cloud, under 5%, orange. A pale green band under the nodes marks GRCh38's path, from GSTM4 and GSTM2 round the GSTM1 loop to GSTM5. Gold rings mark the genes' exons along it, and GSTM4 and GSTM5 run on past the window. GSTM4, GSTM2 and GSTM5 run as thick charcoal strands. GSTM1's loop, labelled 16%, and the non-reference loop beside it, labelled 19%, are blue shell, and a small orange loop hangs off the second. A solid light grey edge off the green band, a little narrower than the charcoal strands, skips GSTM1's loop, lands where the second loop hangs, and is labelled 84%. The caption says the percentages are shares of HPRC haplotypes on each route, that the 19% loop holds GSTM1 too, unaligned to GRCh38's, and that the grey edge skips part of GRCh38's path, and a bar below splits the graph's bp into 43% core, 34 kb, 47% shell, 37 kb, and 9% cloud, 7 kb" width="100%"></a><br>Core, shell and cloud at GSTM1</td></tr>
</table>
<!-- /gallery -->

More, with code, in
[the gallery](https://gmod.org/ggbandage/articles/gallery.html).

## Loading data

- **A GFA file**, local or from a URL, with or without walks:
  `bandage_layout("graph.gfa")`
- **A region of a whole-genome pangenome**, read from a
  [gfa-to-tabix](https://github.com/GMOD/gfa-to-tabix#haplotype-paths) index
  with `region`. The Usage example reads the HPRC v2.1 index hosted on
  jbrowse.org
- **Your own pangenome**: install gfa-to-tabix 5.0 or later from its
  [releases](https://github.com/GMOD/gfa-to-tabix/releases) and index it:

```console
vg convert -f graph.gbz > graph.gfa
gfa-to-tabix graph.gfa --walks --refs GRCh38 -o graph
```

- `--refs GRCh38` means `region` is given in GRCh38 coordinates
- `haplotypes` picks walks by the `sample#haplotype` part of their
  [PanSN](https://github.com/pangenome/PanSN-spec) name
- `unabridged` chooses the haplotypes to read in full. Where haplotypes carry
  long extra sequence, such as a repeat array, a region can be too large to read
  whole. ggbandage reads as many haplotypes in full as it can, draws the rest of
  that sequence as hollow marks that show only its length, and lists those
  haplotypes in a message. `unabridged = "HG002#1"` reads one for certain and
  then as many others as fit, and `unabridged = list(only = "HG002#1")` reads
  that one and no others

## Docs

- [Gallery](https://gmod.org/ggbandage/articles/gallery.html): every figure with
  its code
- [Your own data](https://gmod.org/ggbandage/articles/region-pangenomes.html):
  building, hosting and exporting a region of a graph
- [Layout options](https://gmod.org/ggbandage/articles/layout-options.html):
  walks, facets, layouts, scales and the spec
- [Genes](https://gmod.org/ggbandage/articles/genes.html): adding a gene file,
  what the figure gains and how to restyle it
- [Walk rows](https://gmod.org/ggbandage/articles/walk-rows.html): how to read
  the walk-row bars
- [Reference](https://gmod.org/ggbandage/reference/): every function and its
  arguments

## See also

Other web tools

- [panbandage](https://github.com/GMOD/panbandage): the same graphs in a web
  browser
- [jbrowse-plugin-graphgenomeviewer](https://github.com/GMOD/jbrowse-plugin-graphgenomeviewer):
  the same graphs in JBrowse 2

Other R packages

- [ggtubemap](https://github.com/GMOD/ggtubemap): tube maps of a region exported
  with `bandage_gfa()`
- [ggjbrowse](https://github.com/GMOD/ggjbrowse): gene tracks to stack above
  these figures

JBrowse tutorials

- [Pangenome tutorials on jbrowse.org](https://jbrowse.org/jb2/docs/tutorials/#pangenomes)

How it works

- [Libraries we use, etc.](https://github.com/GMOD/ggbandage/blob/main/docs/developing.md#how-ggbandage-works)

## License

GPL-3.0-or-later, the license of
[bandage-core](https://github.com/GMOD/bandage-core),
[Bandage](https://github.com/rrwick/Bandage) and
[OGDF](https://www.ogdf.uni-osnabrueck.de/).
