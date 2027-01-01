# ADR 0001: Haplotype rows come from an aligner, and ggjbrowse draws them

- **Status:** accepted, 2027-01-01
- **Decides:**
  - ggbandage draws no multi-way synteny rows, meaning a row per haplotype with
    ribbons between adjacent rows in the style of JBrowse's
    MultiWaySyntenyDisplay. `bandage_synteny_rows()` is removed
  - such a figure is drawn by ggjbrowse's `jbrowse_multiway()` from minimap2
    alignments of the haplotypes' sequences
  - `scripts/build-synteny-rows.py` takes each haplotype's stretch of a region
    from the graph, and the ribbons from minimap2
- **Rejects:** ribbons read from the nodes two walks share; those ribbons mended
  by aligning what they leave blank; a minimap2 reader in ggbandage

## Context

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

## Options

- **Mend the graph's ribbons** by aligning the stretches they leave blank. This
  places as many bases as minimap2 does, but C4 is drawn with its copies
  crossed, because the graph had already joined the wrong ones.
- **Read a PAF in ggbandage.** `jbrowse_multiway()` already does, with JBrowse's
  own choice of contig and orientation for each row and genes per row.

## Consequences

- A set of short molecules needs minimap2 settings for short matches, such as
  those in the table above. `asm20` misses blocks under about 100 bp.
- ggbandage has no picture of many walks that share blocks in different orders
  other than the graph itself, with `facet = "walk"` for a panel per walk.
- `bandage_walk_rows()` stays. It draws each walk's length between two reference
  nodes, which the graph states. Its ribbons also pair shared nodes, so a figure
  of which copy matches which should be aligned instead.
