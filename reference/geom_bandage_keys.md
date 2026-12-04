# Each lifted walk's colour bar, as the Bandage view's key draws it

A bar of the walk's colour, or of the scale a shaded walk runs over,
with its name and what it leaves out, at the top left of the panel;
unfaceted, the rest of the graph's key follows.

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
  [autoplot()](https://gmod.github.io/ggbandage/reference/autoplot.bandage_layout.md)
  gives it
