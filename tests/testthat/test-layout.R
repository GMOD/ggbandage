pggb <- test_path("testdata", "ecoli_pggb_subgraph.gfa")
rgfa <- test_path("testdata", "ecoli_rgfa_slice.gfa.gz")

test_that("a force layout lays every node out, with its node table", {
  g <- bandage_layout(pggb)
  expect_s3_class(g, "bandage_layout")
  expect_false(anyNA(g$nodes$length))
  expect_true(all(c("depth", "length", "backbone") %in% names(g$nodes)))
})

test_that("a layout that draws no nodes, a misspelt one and an unknown engine are errors", {
  expect_error(bandage_layout(pggb, layout = "tubemap"), 'a figure draws no "tubemap" layout')
  expect_error(bandage_layout(pggb, layout = "forse"), 'layout.mode takes one of')
  expect_error(bandage_layout(pggb, layout = list(engine = "nope")), "layout.engine")
})

test_that('the layout mode "auto" is an error that names "anchored"', {
  expect_error(bandage_layout(rgfa, layout = "auto"), 'is "anchored" now: write `layout = "anchored"`', fixed = TRUE)
  expect_error(
    bandage_layout(rgfa, layout = list(mode = "auto", spread = "compress")),
    'write `layout = list(mode = "anchored")`',
    fixed = TRUE
  )
})

test_that("the node table places backbone nodes on the reference", {
  g <- bandage_layout(pggb)
  backbone <- g$nodes[g$nodes$backbone, ]
  expect_false(anyNA(backbone$position))
  expect_true(all(backbone$position > 0))
})

test_that("walks facet a panel each, in the core's order", {
  g <- bandage_layout(
    pggb,
    walks = c("K12#1#chr:1004500-1004961", "IAI39#1#chr:2249412-2249872"),
    facet = "walk"
  )
  expect_equal(levels(g$nodes$panel), c("K12", "IAI39"))
  b <- ggplot2::ggplot_build(ggplot2::autoplot(g))
  expect_equal(nrow(b$layout$layout), 2)
})

test_that("a prefix lifts every walk it begins, and a name matching none warns", {
  expect_warning(
    g <- bandage_layout(pggb, walks = c("K12#1", "IAI39", "nope"), facet = "walk"),
    "no walk named nope"
  )
  expect_equal(levels(g$nodes$panel), c("K12", "IAI39"))
})

test_that("an anchored layout draws a bp axis and its rows on y", {
  g <- bandage_layout(rgfa, layout = "anchored")
  expect_true(g$meta$referenceAxis)
  b <- ggplot2::ggplot_build(ggplot2::autoplot(g))
  expect_equal(b$layout$panel_params[[1]]$y$get_labels(), g$rows$label)
})

test_that("a mapped aesthetic replaces the view's colour", {
  g <- bandage_layout(pggb)
  p <- ggplot2::ggplot(g) + geom_bandage_nodes(ggplot2::aes(colour = length))
  d <- ggplot2::layer_data(p)
  expect_false(identical(d$colour, nodes_of(g)$color))
})

test_that("faded ink is mixed with the background, not stacked", {
  expect_equal(ink("#000000", 0.5, "white"), "#808080")
  expect_equal(ink("#ff0000", 1, "white"), "#FF0000")
})

test_that("a GFA reads from a URL, plain or gzipped", {
  skip_on_os("windows")
  for (path in c(pggb, rgfa)) {
    url <- paste0("file://", normalizePath(path))
    expect_identical(read_text(url), read_text(path))
  }
})

test_that("a stress layout is sized for the width and height it is fit to, a compressed one for the width, and an FMMM one for neither", {
  at <- function(width, height, ...) {
    g <- bandage_layout(rgfa, width = width, height = height, ...)
    g$nodes[c("node", "x", "y")]
  }
  expect_identical(at(900, 800), at(1200, 100))
  expect_false(identical(at(900, 800, layout = list(engine = "stress")), at(1200, 800, layout = list(engine = "stress"))))
  expect_false(identical(at(1200, 100, layout = list(engine = "stress")), at(1200, 800, layout = list(engine = "stress"))))
  expect_false(identical(at(900, 800, layout = list(spread = "compress")), at(1200, 800, layout = list(spread = "compress"))))
  expect_identical(at(1200, 100, layout = list(spread = "compress")), at(1200, 800, layout = list(spread = "compress")))
})
