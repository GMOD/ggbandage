# ggbandage

R ggplot2 style plotting of
[Bandage](https://github.com/rrwick/Bandage), the assembly graph viewer
by Ryan Wick and colleagues ([Wick et
al. 2015](https://doi.org/10.1093/bioinformatics/btv383)).

ggbandage draws the layouts that
[`@jbrowse/bandage-core`](https://github.com/GMOD/bandage-core) computes
as ordinary ggplot2 layers, so a graph works with scales, themes,
`patchwork` and vector output like any other plot. ggbandage is a
[GMOD](https://gmod.org) project, like [JBrowse](https://jbrowse.org)
and its graph genome viewer.

The package is not on CRAN yet, so install it from GitHub:

``` r

pak::pak("GMOD/ggbandage")
```

## Usage

``` r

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

![GRCh38 and HG00097#1 at LPA’s KIV-2 repeat, a panel each, shaded
yellow to red along each walk: HG00097#1 walks a 22 kb loop that GRCh38
skips](https://raw.githubusercontent.com/GMOD/ggbandage/main/gallery/kiv2_walks.png)

GRCh38 and HG00097#1 at LPA’s KIV-2 repeat, a panel each, shaded yellow
to red along each walk: HG00097#1 walks a 22 kb loop that GRCh38 skips

[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
takes a graph and returns its nodes, edges and walks as data frames,
laid out as Bandage lays them out;
[`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)
draws them. `walks` lifts the walks it names out of the graph, here
coloured along their length, and `facet` gives each a panel.

## Gallery

[TABLE]

More, with code, in [the
gallery](https://github.com/GMOD/ggbandage/blob/main/docs/gallery.md).

## Loading data

[`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
reads a GFA file from disk or a URL, including an assembly graph that
has no walks.

A whole-genome pangenome is too large to load in full. Index it with
[gfa-to-tabix](https://github.com/GMOD/gfa-to-tabix#haplotype-paths),
then pass `region` to read one locus. The Usage example reads HPRC v2.1,
which is already indexed on jbrowse.org. To index another graph, install
gfa-to-tabix 5.0 or later from its
[releases](https://github.com/GMOD/gfa-to-tabix/releases) and run:

``` console
vg convert -f graph.gbz > graph.gfa
gfa-to-tabix graph.gfa --walks --refs GRCh38 -o graph
```

`--refs` sets the genome whose coordinates `region` is given in. Walks
are named in [PanSN](https://github.com/pangenome/PanSN-spec) form, and
`haplotypes` selects them by `sample#haplotype`.

## Docs

The [site](https://gmod.org/ggbandage/) has the articles and a reference
page for every function.

- [Gallery](https://github.com/GMOD/ggbandage/blob/main/docs/gallery.md):
  every figure with its code
- [Your own
  data](https://gmod.org/ggbandage/articles/region-pangenomes.html):
  building, hosting and exporting a region of a graph
- [Layout
  options](https://gmod.org/ggbandage/articles/layout-options.html):
  walks, facets, layouts, genes, scales and the spec
- [Walk rows](https://gmod.org/ggbandage/articles/walk-rows.html):
  reading the bars
- [Reference](https://gmod.org/ggbandage/reference/): every function and
  its arguments

## See also

- [BandageJS](https://github.com/GMOD/BandageJS): the same graphs in a
  web browser
- [jbrowse-plugin-graphgenomeviewer](https://github.com/GMOD/jbrowse-plugin-graphgenomeviewer):
  the same graphs in JBrowse 2
- [ggtubemap](https://github.com/GMOD/ggtubemap): tube maps of the GFA
  [`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
  returns
- [ggjbrowse](https://github.com/GMOD/ggjbrowse): gene tracks to stack
  above
- [Pangenome tutorials on
  jbrowse.org](https://jbrowse.org/jb2/docs/tutorials/#pangenomes)
- [How it
  works](https://github.com/GMOD/ggbandage/blob/main/docs/developing.md#how-ggbandage-works):
  the JavaScript libraries behind it

## License

GPL-3.0-or-later, as
[bandage-core](https://github.com/GMOD/bandage-core),
[Bandage](https://github.com/rrwick/Bandage) and
[OGDF](https://www.ogdf.uni-osnabrueck.de/) are.
