# Walk rows

[`bandage_walk_rows()`](https://gmod.org/ggbandage/reference/bandage_walk_rows.md)
draws each walk as a bar. The bar’s length is the bp the walk has
between the reference nodes that flank the region. The reference is on
top, and below it are the walks that reach both flanks, longest first. A
repeat expansion shows as a longer bar, which a node layout does not
show. The gallery has
[KIV-2](https://gmod.org/ggbandage/articles/gallery.html#kiv-2-copy-number-as-walk-rows)
and
[amylase](https://gmod.org/ggbandage/articles/gallery.html#amylase-haplotypes-from-146-to-474-kb)
examples.

``` r

library(ggbandage)

walks <- "https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz"
kiv2 <- "chr6:160,616,004-160,646,753"
haplotypes <- c("HG00097#1", "HG00099#1", "HG00133#2", "HG01123#1", "HG02055#1")
rows <- bandage_walk_rows(walks, kiv2, haplotypes = haplotypes)
autoplot(rows)
```

![Walk rows at KIV-2: GRCh38 spans 31 kb between the flanking reference
nodes and HG00133#2 164 kb, the extra copies falling into blocks A, B
and C](kiv2_rows.png)

Walk rows at KIV-2: GRCh38 spans 31 kb between the flanking reference
nodes and HG00133#2 164 kb, the extra copies falling into blocks A, B
and C

## Reading walk rows

- **x axis:** distance from the left flank in bp, kb or Mb, counted
  along each walk rather than in reference coordinates
- **Line beside a bar:**
  - the bp the bar shows, such as 31 kb for GRCh38 at KIV-2
  - `≥` before that number where the walk’s contig runs on past an end
    of the bar
  - the walk’s change in bp against the reference, where the walk
    crosses the whole window
  - `// N kb`, the bp that the row’s slashes stand for

| Mark | Key | Meaning |
|----|----|----|
| Gradient colour | The position scale | Sequence on the reference’s path, coloured by the reference position it covers. A duplicated stretch repeats the colours, and an inverted stretch shows them in reverse order |
| Charcoal | sequence not on GRCh38#0’s path, by the reference’s name | Sequence on non-reference nodes. This sequence can still resemble the reference, as an extra repeat copy does |
| Letter | The block letters | A block of non-reference nodes that two or more drawn rows walk. A is the block with the most bp. [`autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html) fills the three largest blocks |
| Pale grey, solid grey rim | length only: sequence not read, over a count such as 3 of 90 haplotypes | A stretch of a haplotype that the cut did not read in full, so only its length is known. A mark with room carries its length inside, such as `106 kb · length only`. It takes the inks of the hollow mark in a graph drawing, and its `kind` in `rows$runs` is `abridged`. The row gets no ribbons or letters, and its line ends `not compared`. `unabridged = "HG002#1"` reads that haplotype in full. Walk files only |
| White, dashed outline | away from the window | The walk’s sequence away from the window, either elsewhere on the reference or left out of the graph. Walk files only |
| White, solid dark outline | left out of graph | bp of the walk’s contig that the graph builder dropped. Walk files only |
| White, solid dark outline, the whole row | no step on the reference | The haplotype has no step on the reference across the window, and no line is drawn beside the row. `rows$rows$readout` gives the stretch between the ends of the haplotype’s departure and the haplotype’s bp across it. Walk files only |
| White, dotted pale outline | own sequence not drawn | Sequence of the walk between the ends of a departure, on nodes the cut did not read. Walk files only |
| White, dotted dark outline | not drawn or left out of graph | Some sequence of each of the two kinds above. Walk files only |
| White, dashed outline | not drawn | Graph sequence beyond the drawn part, or sequence the walk went on to after it left the view |
| Black box on the reference’s row, named above | gene on GRCh38 | A gene of the file given as `genes`, over its whole span. The file annotates the reference, so the other rows have none. See [Genes](https://gmod.org/ggbandage/articles/genes.html#genes-on-walk-rows) |
| White chevrons pointing left | walked against GRCh38#0’s direction | A stretch the walk steps against the reference’s strand |
| Slash across a white stretch | none | A stretch away from the window drawn shorter than its bp. The `// N kb` in the line is the total bp the row has away from the window |
| Pale blue ribbon | ribbon: next row walks the same nodes | Neighbouring rows walk the same graph nodes |
| Violet ribbon | ribbon: next row walks them backwards | Neighbouring rows walk the same graph nodes backwards |

- When a line is longer than the room beside its bar, whole parts are
  cut from its end and `…` closes it. `rows$rows$line` holds the whole
  line, and `rows$rows$readout` holds everything else bandage-core
  reports about the row
- Shared nodes mean similar sequence, not shared ancestry
- Use `autoplot(rows, ribbons = FALSE)` to leave out the ribbons, for
  example when the rows share almost every node
- `sort = "shared"` sets the spec’s `rows.sort`. It puts each row under
  the row it shares the most nodes with. The order is for layout only
  and does not show relatedness
- The returned object holds these tables:
  - `rows$rows` has the `bp`, line and readout of each walk
  - `rows$runs` has each stretch of each bar
  - `rows$links` has each ribbon
  - `rows$blocks` has each stretch of a block

## Edge cases

- **Readout vs layout:** A layout’s walk key counts the whole cut,
  including the `context` bp past each end of the region. At KIV-2, the
  key reads 32.8 kb for GRCh38 and the walk rows read 31 kb
- **A colour for a paralogue:** A copy that the graph threads through a
  different reference paralogue is drawn in that paralogue’s colours
- **A reference that walks nodes twice:** A syng or pggb graph can fold
  a duplication in the reference onto the nodes of one copy. Each copy
  in a row is then drawn in the colours of the reference copy it
  continues. The colours switch where the row walks a node that only one
  reference copy holds. The reference row itself stays a smooth gradient
- **Letters:** A block keeps the same letter wherever it recurs. A
  letter that appears twice in one row means the row walks some of the
  block’s nodes twice, or other sequence splits the block. A block gets
  a letter once a stretch of it reaches 1.2% of the longest bar. The
  blocks depend on which rows are drawn, so another row can split a
  block
- **Ribbons in a repeat:** The ribbons show the one pairing of the
  copies that keeps both rows in order. Rows can still share nodes where
  no ribbon is drawn
- **One-flank walks:** A walk measured from one flank gets no ribbons or
  letters, and its line and readout end `· no ribbons`
- **Dotted gaps:** A dotted outline marks the walk’s sequence between
  the ends of a departure, on nodes the cut did not read. The nodes of a
  W line that visits no reference node are one example, because they are
  not in the walk file
- **Placement choice:** A row’s `readout` ends `placement choice` where
  an end of a departure lies on a node that the reference passes more
  than once. The program that wrote the walk file chose which pass the
  step takes. Another pass would move the departure or remove it, as
  where a walk follows one copy of a collapsed repeat
