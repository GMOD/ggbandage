# ADR 0001: Haplotype rows come from an aligner, and ggjbrowse draws them

- **Status:** accepted, 2027-01-01
- **Decides:**
  - ggbandage draws graphs, and no rows with one haplotype each.
    `bandage_synteny_rows()`, `bandage_walk_rows()` and `geom_bandage_blocks()`,
    which lettered the walk rows' blocks on a graph, are removed
  - a figure of haplotype rows is drawn by ggjbrowse's `jbrowse_multiway()` from
    minimap2 alignments of the haplotypes' sequences
  - `scripts/build-synteny-rows.py` takes each haplotype's stretch of a region
    from the graph, and the ribbons from minimap2
- **Rejects:** ribbons read from the nodes two walks share; those ribbons mended
  by aligning what they leave blank; walk rows without ribbons; a minimap2
  reader in ggbandage

## Context

### Synteny rows

`bandage_synteny_rows()` joined two adjacent rows wherever their walks step on
the same node, each pass through a node paired once. Such a ribbon is right only
where the graph put the right copies on one node.

On 2026-12-31 we compared rows read from the HPRC v2.1 Minigraph-Cactus graph
with minimap2 `-x asm20` alignments, for 20 random haplotypes at 29 loci picked
as hard and 15 random windows:

|                                                | Hard loci | Random windows |
| ---------------------------------------------- | --------- | -------------- |
| Rows compared                                  | 525       | 300            |
| minimap2 places at least 1 kb more of the row  | 187       | 10             |
| The graph places at least 1 kb more of the row | 15        | 0              |

143 genes lie under the same gene of GRCh38 only in the minimap2 rows, and 16
only in the graph's. At NPHP1, half the haplotypes have a 170 kb inversion, and
the graph has no node for the inverted sequence. The graph is better at
HLA-DRB1, and minimap2 misses a 19 kb inversion at AMY1.

In the random windows, nine of the ten rows where minimap2 places more are in
one window that overlaps PGA, a hard locus. The comparison covers human
haplotypes only, in JBrowse's graph rows, which also pair the nodes that walks
share. Its scripts and data are in a folder named `graph-vs-aligner-2026-12-31`,
outside this repository.

The one figure made with `bandage_synteny_rows()` was of nine _Toxoplasma_
mitochondrial circles. They are a hard case for an aligner, since the blocks the
circles share are as short as 40 bp. Of the 6,727 bp that adjacent circles share
on a node:

| Rows from                                                           | bp joined | bp joined to another place |
| ------------------------------------------------------------------- | --------- | -------------------------- |
| minimap2 `-x asm20`                                                 | 6,046     | 1                          |
| `bandage_synteny_rows()`                                            | 6,498     | 0                          |
| minimap2 `-k 11 -w 3 -n 1 -m 20 -s 30 -N 50 -p 0.1 -r 50,50 -z 100` | 6,727     | 8                          |

`bandage_synteny_rows()` left out 229 bp because it paired each pass once.
circle9 passes blocks J and B and the start of M twice, and circle2 passes them
once.

### Walk rows

`bandage_walk_rows()` drew each haplotype as a bar, coloured by GRCh38 position
where its walk is on GRCh38's path and charcoal or lettered elsewhere, with
ribbons between the nodes adjacent bars share. They are removed because aligned
rows are the picture we want, and a package that draws graphs is not the place
for a second kind. Their accuracy alone would not have been a reason:

- **Lengths** were right.
- **Charcoal** showed the route a walk takes in the graph. A reader could take
  it for sequence GRCh38 lacks, which a third of it was not in the sets below.
- **Letters** misled. Two blocks with different letters could be the same
  sequence, as A and B in HG00133#2 at KIV-2 are at 99.9% identity.
- **Ribbons** were right in ordinary regions and incomplete where copies differ
  in number.

We aligned the rows of three figures, and of a set made for C4, with minimap2
`-x asm20`, each to the row above it and to GRCh38. An off-path stretch has a
free copy where GRCh38 has a copy of it that the row does not already walk. A
ribbon is clearly wrong where another place fits better by 0.2% identity or more
over 5 kb. The last column is what a one-to-one alignment joins and the ribbons
do not:

| Region  | Haplotypes | Drawn off GRCh38's path | Of that, with a free copy in GRCh38 | Joined by ribbons | Of that, clearly wrong | Left out by ribbons |
| ------- | ---------- | ----------------------- | ----------------------------------- | ----------------- | ---------------------- | ------------------- |
| KIV-2   | 5          | 275 kb                  | 30 kb                               | 207 kb            | 30 kb                  | 57 kb               |
| Amylase | 6          | 492 kb                  | 238 kb                              | 1,081 kb          | 4 kb                   | 186 kb              |
| C4      | 3          | 33 kb                   | 0                                   | 244 kb            | 3 kb                   | 0                   |
| CFH     | 2          | 0.8 kb                  | 0                                   | 436 kb            | 0                      | 0                   |

Two thirds of the off-path sequence is copies beyond GRCh38's count, which
GRCh38 does lack. The rest is mostly at amylase, where HG002#1 is as long as
GRCh38 and has 75 kb of charcoal. At KIV-2, a one-to-one alignment joins all
58.5 kb of HG01123#1 to the row above, and ribbons joined 1.2 kb.

An earlier version of this record said that all off-path sequence matches GRCh38
at 95% or more, and took that for a fault. Every copy of a repeat matches the
others, so it is not one. It also counted ties as wrong ribbons.

## Options

- **Mend the graph's ribbons** by aligning the stretches they leave blank. This
  places as many bases as minimap2 does, but C4 is drawn with its copies
  crossed, because the graph had already joined the wrong ones.
- **Read a PAF in ggbandage.** `jbrowse_multiway()` already does, with JBrowse's
  own choice of contig and orientation for each row and genes per row.
- **Keep walk rows without ribbons and letters.** What is left is right, with a
  caption that says what charcoal means. We left it out for scope. The key of a
  graph drawing gives the length of each walk shaded along itself.

## Consequences

- A set of short molecules needs minimap2 settings for short matches, such as
  those in the table above. `asm20` misses blocks under about 100 bp.
- ggbandage has no picture of many walks that share blocks in different orders
  other than the graph itself, with `facet = "walk"` for a panel per walk.
- `bandage_walk_steps()` stays. It gives each walk's nodes, strands and bp as a
  table, for a figure that needs them.
- bandage-core, BandageJS and JBrowse's graph plugin still have walk rows.
