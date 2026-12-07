# Draw synteny rows

Each walk's row of block arrows, coloured by class, with its whole genes
bracketed and named above it, the ribbons between adjacent rows under
the rows, and any joins dashed across their row.

## Usage

``` r
# S3 method for class 'bandage_synteny_rows'
autoplot(object, ..., ribbons = TRUE, names = TRUE)
```

## Arguments

- object:

  a `bandage_synteny_rows`

- ...:

  unused

- ribbons:

  draw the ribbons between adjacent rows

- names:

  write each block's name in it, where the block is 2.5% of the longest
  row or more

## Value

a ggplot
