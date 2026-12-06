# Walk rows as the Bandage view draws them

A bar per walk on an axis of bp along the row, in bp, kb or Mb by the
longest bar, the walk's label on y and its line past the bar's end.
Sequence on the reference's path takes the colour of the reference
position it covers, so a duplicated stretch of the reference shows the
same colours wherever it recurs and an inverted one shows them reversed.
Charcoal is sequence on non-reference nodes, keyed `sequence not on` the
reference's `path`, which may still resemble the reference, as an extra
repeat copy does. A letter marks a block of non-reference nodes that two
or more drawn rows walk, the same letter wherever the block recurs, and
the three largest blocks are filled and the rest grey, except under
`hues = "walk"`, which outlines every block. A hollow mark, pale grey
under a solid grey rim, is a stretch of a haplotype the cut did not read
in full, which has its length alone: it is drawn in the inks of the
graph's hollow mark, with its length and `length only` inside where it
has room, in smaller text down to 5.5 pt or as its length alone where
that is what fits, and keyed `length only: sequence not read` over the
haplotypes that have one, such as `3 of 90 haplotypes`. White chevrons
pointing left mark a stretch walked against the reference's strand.
White under a hairline is sequence the bar does not draw: for a cut from
a walk file, dashed where the walk is away from the window, elsewhere on
the reference or left out of the graph, drawn no wider than a small
fixed share of the reference's bar and crossed by a slash where that
shortens it, solid dark where a departure says the graph lacks it or the
haplotype has no step on the reference across the window, and dotted
where it is the walk's own sequence the cut did not read. The line past
a bar gives `// N kb` for the bp its slashes stand for; the rest, as
where a walk went on nodes filed elsewhere in the file and "placement
choice" where a departure's place was the walk file writer's choice, is
in the rows' `readout` column. Ribbons join the graph nodes neighbouring
rows share, violet where one row walks them backwards. Inside a repeat,
the ribbons show one pairing of the copies that keeps both rows in
order, and a missing ribbon does not mean the rows share nothing there.

## Usage

``` r
# S3 method for class 'bandage_walk_rows'
autoplot(
  object,
  ...,
  readouts = TRUE,
  ribbons = TRUE,
  hues = c("viridis", "rainbow", "walk"),
  layout = NULL
)
```

## Arguments

- object:

  a `bandage_walk_rows`

- ...:

  unused

- readouts:

  write each row's `line` past its bar's end: its length and its
  difference from the reference. A line longer than the room beside its
  bar is cut by whole parts at the end and closed with an ellipsis

- ribbons:

  join the graph nodes neighbouring rows share

- hues:

  `"viridis"`; `"rainbow"` for the Bandage view's position hues, as
  [`scale_fill_bandage_rainbow()`](https://gmod.org/ggbandage/reference/scale_colour_bandage.md)
  draws them, to set walk rows under a layout coloured by position; or
  `"walk"` for each row in the colours `layout` lifts its walk in, a
  flat colour or a progress ramp, to set rows under walks lifted
  together. A ramp takes each bp of the bar the colour the drawing gives
  that contig position, so it starts past the ramp's first colour where
  the cut reaches beyond the flank. A walk lifted with
  `color = list(field = "pass")` takes each pass's colour on the nodes
  it steps again, as its threads do. A grey strip above a row marks
  where its walk runs on the reference's path

- layout:

  the `bandage_layout` drawn above the rows. A row whose walk the layout
  lifts takes the name the layout's key gives it, and a swatch beside it
  where the walk is one flat colour; `hues = "walk"` takes the row's
  colours from there
