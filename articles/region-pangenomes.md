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
| Draw it as | walks lifted or faceted, and walk rows | the graph’s structure, over megabases |

- [`bandage_layout()`](https://gmod.org/ggbandage/reference/bandage_layout.md)
  and
  [`bandage_gfa()`](https://gmod.org/ggbandage/reference/bandage_gfa.md)
  read either kind of index, given a `region`
- [`bandage_walk_rows()`](https://gmod.org/ggbandage/reference/bandage_walk_rows.md)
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
