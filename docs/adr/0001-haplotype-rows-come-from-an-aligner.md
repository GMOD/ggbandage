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

The comparison covers human haplotypes only, in JBrowse's graph rows, which also
pair the nodes that walks share. Its scripts and data are in a folder named
`graph-vs-aligner-2026-12-31`, outside this repository.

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
ribbons between the nodes adjacent bars share. We aligned the rows of four
figures with minimap2 `-x asm20`, each to the row above it and to GRCh38:

| Region  | Haplotypes | Drawn off GRCh38's path | Of that, GRCh38's row matches at 95% or more | Joined by ribbons | Of that, not on the best match |
| ------- | ---------- | ----------------------- | -------------------------------------------- | ----------------- | ------------------------------ |
| KIV-2   | 5          | 275 kb                  | 275 kb                                       | 207 kb            | 118 kb                         |
| Amylase | 6          | 492 kb                  | 492 kb                                       | 1,081 kb          | 193 kb                         |
| C4      | 3          | 33 kb                   | 33 kb                                        | 244 kb            | 12 kb                          |
| CFH     | 2          | 0.9 kb                  | 0.8 kb                                       | 436 kb            | 1.3 kb                         |

The off-path colours therefore marked further copies of GRCh38's own sequence as
if GRCh38 lacked them, in the repeat expansions the rows were made to show. At
KIV-2, all 58.5 kb of HG01123#1 matches the row above, and ribbons joined 1.2 kb
of it. Copies there are nearly identical, so some best matches are ties. The
rows were right at CFH, a plain deletion, which the graph drawing shows by
itself.

## Options

- **Mend the graph's ribbons** by aligning the stretches they leave blank. This
  places as many bases as minimap2 does, but C4 is drawn with its copies
  crossed, because the graph had already joined the wrong ones.
- **Read a PAF in ggbandage.** `jbrowse_multiway()` already does, with JBrowse's
  own choice of contig and orientation for each row and genes per row.
- **Keep walk rows without ribbons.** The bars' lengths are right, but the
  off-path colours have the same fault, and the key of a graph drawing already
  gives the length of each walk shaded along itself.

## Consequences

- A set of short molecules needs minimap2 settings for short matches, such as
  those in the table above. `asm20` misses blocks under about 100 bp.
- ggbandage has no picture of many walks that share blocks in different orders
  other than the graph itself, with `facet = "walk"` for a panel per walk.
- `bandage_walk_steps()` stays. It gives each walk's nodes, strands and bp as a
  table, for a figure that needs them.
- bandage-core, BandageJS and JBrowse's graph plugin still have walk rows.
