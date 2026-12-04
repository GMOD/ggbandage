# A walk lifted by pass, along its own length

A bar for each walk a layout lifts with `color = list(field = "pass")`,
in the walk's own colour, each stretch on a node it steps again in the
colour of the pass it is on. Over the bar, a line over each of a pass's
stretches, a dotted hairline joining them, and the pass's name, with the
bp it steps again, over its longest stretch where it does not run into a
name already written along a bar as wide as the layout's `width`, as
bandage-core's figure draws it. Stack it under the layout's plot with
patchwork, as `autoplot(g) / bandage_pass_bar(g)`.

## Usage

``` r
bandage_pass_bar(layout)
```

## Arguments

- layout:

  a `bandage_layout` that lifts a walk by pass

## Value

a ggplot
