# Each lifted walk's colour bar, as the Bandage view's key draws it

A bar of the walk's colour, or of the scale a shaded walk runs over,
with its name and what it leaves out, at the top left of the panel;
unfaceted, the rest of the graph's key follows. A skip's row draws its
arch alone, solid or dashed as the drawing paints it,
`skips part of K12 chr`, and a line end's row its tip leaving a node,
`continues outside the region`, each as bandage-core draws it, from the
layout's `graph_key_marks`.

## Usage

``` r
geom_bandage_keys(data = NULL, text = TRUE)
```

## Arguments

- data:

  a `bandage_layout`, or `NULL` for the plot's

- text:

  write each entry's words beside its bar; faceted, the panel's title
  already does. A bar without its words stands just above the panel,
  clear of the drawing, so it needs a coord with `clip = "off"` and room
  under the panel's title, as
  [autoplot()](https://gmod.org/ggbandage/reference/autoplot.bandage_layout.md)
  gives it
