# Your own data

A whole-genome pangenome is too large to load into R, so ggbandage works
on one region at a time:

- [gfa-to-tabix](https://github.com/GMOD/gfa-to-tabix) indexes the graph
  once by reference coordinate
- ggbandage reads the graph of one region from that index, which can be
  a local file or a URL
- You get the region back as a figure, as GFA for other tools, or as a
  syng graph of that region

ggbandage downloads only the blocks under the region. It reads KIV-2
with five haplotypes from the hosted 1.2 GB HPRC walk file in about 3 s.

## Genome graphs

- A **genome graph** stores DNA as sequence segments (nodes) joined by
  links (edges). [GFA](https://gfa-spec.github.io/GFA-spec/GFA1.html) is
  the file format for genome graphs
- A **pangenome graph** holds many genomes and stores each haplotype as
  a **walk**, the list of segments the haplotype passes through. HPRC
  names a walk `sample#haplotype#contig`, such as
  `HG00097#1#JBIRDD010000043.1`
- ggbandage also draws de novo assembly graphs, which have no walks

## Two kinds of index

|  | Walk file | Segment index |
|----|----|----|
| Input GFA | base-level, with W or P lines | an rGFA (`*.sv.gfa.gz`), or a plain GFA with `--reference` |
| Command | `gfa-to-tabix graph.gfa --walks --refs GRCh38 -o graph` | `gfa-to-tabix graph.sv.gfa.gz -o graph` |
| Files | `graph.GRCh38.walks.gz` and its `.idx` | `graph.graph.bed.gz` and its `.tbi` |
| Holds | every haplotype’s walk through the region | the segments and links under the region |
| Draw it as | walks lifted or faceted | the graph’s structure, over megabases |

- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  and
  [`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
  read either kind of index, given a `region`
- [`bandage_walk_steps()`](https://gmod.org/ggbandage/reference/bandage_walk_steps.md)
  needs a walk file

Versions of gfa-to-tabix before 2.0, and later versions run with
`--format 1`, write a segment index as two files, `graph.segs.bed.gz`
and `graph.links.bed.gz`. ggbandage also reads that pair, given the path
to the `.segs.bed.gz` file or the prefix `graph`.

## Making a walk file

Install gfa-to-tabix 5.0 or later from its
[releases](https://github.com/GMOD/gfa-to-tabix/releases) or with
`cargo install gfa-to-tabix`. ggbandage reads walk format 8, which
gfa-to-tabix writes from version 5.0, so rebuild any walk file made with
an older version.

- If the graph comes as a `.gbz` file, as HPRC graphs do, convert it to
  GFA:

  ``` console
  vg convert -f graph.gbz > graph.gfa
  ```

- Index the graph. `--refs` names the genome whose coordinates you will
  give in `region`:

  ``` console
  gfa-to-tabix graph.gfa --walks --refs GRCh38 -o graph
  ```

  The command writes `graph.GRCh38.walks.gz` and the directory
  `graph.GRCh38.walks.gz.idx`

- Read the walk file from disk, or put the `.walks.gz` file and its
  `.idx` directory on a web server. A server that supports range
  requests, such as Amazon S3, sends just the tiles ggbandage asks for.
  A server without range support, such as `python -m http.server`, sends
  the whole file on every read

## Reading a region

``` r

library(ggbandage)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
g <- bandage_layout(walks, region = "chr1:196,640,001-196,900,000", haplotypes = c("HG00097#1", "HG02055#1"))
```

- `region` takes a locus written the way a genome browser writes it.
  `"chr6"` matches `GRCh38#0#chr6` when exactly one sequence name ends
  that way
- `haplotypes` lists the `sample#haplotype` walks to include. The
  default is every walk
- `unabridged` chooses which haplotypes to read in full. Where
  haplotypes carry long extra sequence, such as a repeat array, a region
  can be too large to read whole. ggbandage reads as many haplotypes in
  full as it can and draws the rest of that sequence as hollow marks
  that show only its length:
  - `"auto"`, the default, reads as many haplotypes in full as fit
  - `c("HG00097", "HG02055#1")` reads the haplotypes it names for
    certain, by sample, haplotype or full walk name, and then as many of
    the others as fit
  - `list(only = c("HG00097", "HG02055#1"))` reads the haplotypes it
    names for certain and no others
  - `TRUE`, or `"all"`, reads every haplotype for certain, which can be
    slow over a dense region
  - `FALSE`, or `"none"`, reads none in full
  - Under `"auto"` or a vector of names, a message lists the haplotypes
    drawn as length only, and nothing is printed when every one was
    read. `FALSE` and `list(only = )` ask for length only, so they print
    nothing
  - A haplotype read for certain that is too large to read in full, or
    whose sequence could not be read, is an error. So is a name that
    matches no haplotype of the region, such as a misspelt sample

The 300 kb around LPA’s KIV-2 repeat is such a region:

``` r

g <- bandage_layout(walks, region = "chr6:160,500,001-160,800,000")
#> 291 of 463 haplotypes are drawn as length only over chr6:160500001-160800000: the sequence there was not read, to keep the cut small.
#> - CHM13#0: 90 kb
#> - HG00128#1: 90 kb
#> - HG00128#2: 93 kb
#> - HG00133#1: 106 kb
#> - HG00133#2: 123 kb
#> - and 286 more
#> unabridged = c("CHM13#0") reads the ones you name; unabridged = TRUE reads every one and can be slow.
```

The other arguments of a walk file cut:

- `context` adds that many bp of reference past each end of the region.
  The default is the amount the browser readers keep
- `links` chooses which links to draw:
  - `"walked"`, the default, draws the links that the shown haplotypes
    walk
  - `"between"` draws the links that any haplotype takes between the
    shown nodes

## Exporting a region

[`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
returns the region as GFA text. You can pass the text to any tool that
reads GFA, such as odgi or ggtubemap’s `read_gfa()`:

``` r

gfa <- bandage_gfa(walks, region = "chr6:160,616,004-160,646,753", haplotypes = c("HG00097#1", "HG00133#2"))
writeLines(gfa, "kiv2.gfa")
```

Each W line in the output contains the haplotype’s contig and the walk’s
span on that contig, such as
`W HG00133 2 CM090065.1 162127148 162293018`. With these spans you can
find each haplotype’s sequence in its assembly.

## A syng graph of a region

`scripts/build-syng-region.sh` in the source repository builds a
[syng](https://github.com/richarddurbin/syng) graph of one region from
the HPRC walk file, with no alignment step:

``` console
scripts/build-syng-region.sh chr1:25,250,000-25,450,000 rhd HG01258#2,HG01106#1
```

- The script calls
  [`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
  to read the region, and takes each haplotype’s contig span from the W
  lines
- The script fetches each haplotype’s span from GenBank and the GRCh38
  and CHM13 spans from UCSC, all on GRCh38’s strand
- [impg](https://github.com/pangenome/impg) builds the syng graph and
  writes `rhd.syng.gfa.gz`

The `IMPG` environment variable sets the impg binary the script runs.
The default is `impg` on the `PATH`.

ggbandage includes the RHD graph the script built, and [the
gallery](https://gmod.org/ggbandage/articles/gallery.html#rhd-deletion-and-duplication-in-an-impg-syng-graph)
shows a figure of it:

``` r

rhd <- system.file("extdata", "rhd.syng.gfa.gz", package = "ggbandage")
autoplot(bandage_layout(rhd))
```

## Haplotype rows of a region

`scripts/build-synteny-rows.py` in the source repository aligns
haplotypes to one another over a region, for a figure of one row per
haplotype, each joined to the row above:

``` console
scripts/build-synteny-rows.py chr6:160,600,001-160,665,000 kiv2 HG00097#1,HG01167#1
```

The gallery has two figures made this way, of the [KIV-2
repeat](https://gmod.org/ggbandage/articles/gallery.html#kiv-2-repeats-from-6-to-31)
and the [amylase
genes](https://gmod.org/ggbandage/articles/gallery.html#amylase-haplotypes-with-one-to-seven-copies-of-amy1).
The scripts need Python 3, samtools, tabix, minimap2, and R with
ggbandage and the development version of
[ggjbrowse](https://github.com/GMOD/ggjbrowse) from GitHub.

- The script finds each haplotype’s stretch with
  [`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md).
  Pieces of one contig under 50 kb apart are one stretch, with what the
  graph leaves out between them. It stops where a haplotype lies in
  pieces otherwise
- It also stops where a stretch does not start and end where the region
  does, or where its contig has the region’s sequence again within 50 kb
  of the stretch, common repeats aside. A stretch cut short looks like a
  deletion. A wider region usually has it whole: at haptoglobin, some
  haplotypes have copies past the end of a 30 kb region
- It fetches the sequences from HPRC release 2 and GRCh38 from UCSC, and
  aligns each row to the row above with
  [minimap2](https://github.com/lh3/minimap2). The graph gives the
  stretches and takes no part in the alignment, because it can have two
  haplotypes’ different copies of a gene on one node, and can lack a
  node for an inverted stretch
- It finds each copy of GRCh38’s genes on each row, by aligning the
  gene’s RefSeq transcript to the row’s own sequence, so a haplotype’s
  extra copies and missing genes show. Set `GENES` to a bgzipped GFF3 on
  GRCh38 to use other genes
- It writes `kiv2/ribbons.paf` and `kiv2/rows.tsv`, and for each row a
  BED file of its genes, and one of its tandem repeats, where it finds
  three or more in a row

A copy takes a gene’s name where that gene fits it better than any other
by 5 bases or more. Copies that several genes fit alike take what their
names share: `AMY1` for `AMY1A`, `AMY1B` and `AMY1C`, whose transcripts
are identical. A word after a name says how a copy is unlike GRCh38’s
gene:

- `differs`, as `HP differs`: the copy has 50 to 95% of the transcript.
  It can work as well as GRCh38’s does. The common short form of
  haptoglobin, without two exons, reads so
- `-like`, as `HLA-DRB-like`: 85 to 95% of the bases that align are the
  same. It can be a diverged copy, or a gene GRCh38 does not have, so it
  is named for all of the region’s genes that align there
- `part`: the copy has 25 to 50% of the transcript

A gene that runs past the region is compared by its part inside.

A gene that GRCh38’s annotation lacks here has no name to give, so extra
sequence can hold genes the figure does not show. Genes with under 200
bp of transcript are not looked for, and the script lists them.

Two stretches are joined only where neither row has a better match for
its own elsewhere. A gene that the row above lacks is joined to nothing,
though the row above may have one much like it, as `RHCE` is like `RHD`.
Copies of a repeat can be too alike to say which matches which. Each
join in `ribbons.paf` has a tag, `rp`, that says how sure it is:

| `rp` | Meaning |
|----|----|
| `one` | The two stretches match each other best |
| `several` | Another place on either row matches as well, within 0.2% identity |
| `array` | The repeats of a tandem array, joined as a whole |

`scripts/draw-synteny-rows.R` draws the rows with ggjbrowse’s
`jbrowse_multiway()`, to `kiv2.png`:

``` console
scripts/draw-synteny-rows.R --repeats kiv2
```

| Option | Effect |
|----|----|
| `--repeats` | Draws the repeats of the array in place of the genes |
| `--arrows` | Draws each gene as one arrow, for a region too wide to see exons |
| `--genes=AMY1,AMY2A` | Draws only the genes of these names |

Every row is at one scale, so their lengths compare. The key gives each
kind of repeat a colour, `kind 1` the most common: each repeat is at
least 98% identical to one example of its kind.

### Choosing haplotypes

A region can have hundreds of haplotypes in dozens of versions.
bandage-core’s `bandage-haplotypes` command writes a line for each
haplotype, with its own stretch of the region and its variants. LPA
takes it about a minute:

``` bash
npx -p @jbrowse/bandage-core bandage-haplotypes \
  https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz \
  --region chr6:160,531,482-160,664,275 \
  --genes https://jbrowse.org/pangenome/hprc-grch38/genes/GRCh38.genes.bed.gz \
  -o lpa.svg --table lpa.tsv
```

Haplotypes with the same variants are one version. Take one haplotype of
each version that five or more have, then five of those from the
shortest to the longest:

``` r

lpa <- read.delim("lpa.tsv")
lpa$bp <- lpa$end - lpa$start + 1
lpa$carriers <- ave(lpa$bp, lpa$variants, FUN = length)

common <- subset(lpa[!duplicated(lpa$variants), ], carriers >= 5)
common <- common[order(common$bp), ]
picks <- common$haplotype[round(seq(1, nrow(common), length.out = 5))]
paste(picks, collapse = ",")
```

The last line gives the list `build-synteny-rows.py` takes. At LPA the
five run from 153 kb to 269 kb. A version that one or two haplotypes
have can be an assembly error, so check it before you draw it as a real
one.
