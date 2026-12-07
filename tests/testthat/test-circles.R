circles <- test_path("testdata", "circles.gfa")
circle_genes <- test_path("testdata", "circles_genes.bed")
circle_names <- test_path("testdata", "circles_names.tsv")

# each node's first point, as the tables give it, by node
node_points <- function(g) {
  n <- g$nodes[!duplicated(paste(g$nodes$node, g$nodes$mark)), c("node", "mark", "x", "y")]
  n[order(n$node, n$mark), ]
}

# the points both layouts give a node the same way
same_points <- function(a, b) {
  m <- merge(node_points(a), node_points(b), by = c("node", "mark"))
  expect_gt(nrow(m), 0)
  expect_equal(m$x.x, m$x.y)
  expect_equal(m$y.x, m$y.y)
}

test_that("a circular walk's lane takes its closing step, from its last node back to its first", {
  g <- bandage_layout(circles, walks = "ring")
  lanes <- unique(paste(g$edges$from, g$edges$to)[g$edges$mark == "lane"])
  expect_setequal(lanes, c("a+ b+", "b+ c+", "c+ a+"))
})

test_that("a gene on a walk's second pass through a node lands there whole", {
  g <- bandage_layout(circles, walks = "twice", data = list(reference = "twice"), genes = circle_genes)
  expect_equal(g$genes$gene, "geneA")
  expect_equal(g$genes$covered, 1)
})

test_that("genes move no node", {
  plain <- bandage_layout(circles, walks = "twice", data = list(reference = "twice"))
  pinned <- bandage_layout(circles, walks = "twice", data = list(reference = "twice"), genes = circle_genes)
  same_points(pinned, plain)
})

test_that("layouts along one walk share one map, each pinning genes on its own reference", {
  panel <- function(walk) {
    bandage_layout(
      circles,
      walks = walk, genes = circle_genes, data = list(reference = walk),
      layout = list(mode = "force", along = "ring")
    )
  }
  ring <- panel("ring")
  twice <- panel("twice")
  same_points(twice, ring)
  expect_equal(ring$genes$gene, "geneR")
  expect_equal(twice$genes$gene, "geneA")
})

test_that("a node table names nodes, from a file or a data frame", {
  named <- function(nodes) {
    g <- bandage_layout(circles, data = list(nodes = nodes), labels = list(nodes = list(field = "label")))
    l <- g$labels[g$labels$kind == "name", ]
    stats::setNames(l$text, l$item)
  }
  expect_equal(named(list(url = circle_names)), c("a+" = "Alpha", "b+" = "Beta"))
  expect_equal(
    named(data.frame(node = c("c", "d"), label = c("Gamma", "Delta"))),
    c("c+" = "Gamma", "d+" = "Delta")
  )
})

test_that("a node table column colours nodes, and a column no node has is said", {
  g <- bandage_layout(
    circles,
    data = list(nodes = list(url = circle_names)),
    nodes = list(encoding = list(color = list(field = "label")))
  )
  ink <- tapply(g$nodes$color, g$nodes$node, `[`, 1)
  expect_false(ink[["a+"]] == ink[["b+"]])
  expect_warning(
    bandage_layout(circles, data = list(nodes = list(url = circle_names)), labels = list(nodes = list(field = "nickname"))),
    "labels.nodes.field names nickname, which no node of data.nodes has"
  )
})
