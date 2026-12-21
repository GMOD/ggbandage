circles3 <- system.file("extdata", "three-circles.gfa", package = "ggbandage")
genes3 <- system.file("extdata", "three-circles-genes.bed", package = "ggbandage")

test_that("walk steps say which way each step reads its node", {
  s <- bandage_walk_steps(circles3)
  expect_equal(s$strand[s$walk == "two"], c("+", "-", "-", "+"))
})

test_that("each step of a row joins the first unjoined step of the row below on its node, twisted where they read it opposite ways", {
  r <- bandage_synteny_rows(circles3)$ribbons
  key <- paste(r$upper, r$node, r$upper_start, r$lower_start, r$reading)
  expect_equal(key, c(
    "one a 0 0 same", "one b 100 400 opposite", "one c 500 100 opposite",
    "two a 0 0 same", "two c 100 750 opposite", "two b 400 100 opposite"
  ))
})

test_that("a stated ribbons table stands in for the steps'", {
  computed <- bandage_synteny_rows(circles3)$ribbons
  stated <- bandage_synteny_rows(circles3, ribbons = computed[1:2, ])$ribbons
  expect_equal(nrow(stated), 2)
})

test_that("each block takes the class of the gene it helps build whole, else of the piece it holds", {
  b <- bandage_synteny_rows(circles3, genes = genes3)$blocks
  class <- stats::setNames(as.character(b$class), paste(b$walk, b$name, b$start))
  expect_equal(class[["one b 100"]], "geneX whole")
  expect_equal(class[["two c 100"]], "piece of geneX")
  expect_equal(class[["three a 0"]], "no gene")
  expect_equal(class[["three a 650"]], "geneY whole")
  expect_equal(levels(b$class), c(
    "geneX whole", "geneY whole", "piece of geneX", "piece of geneY", "no gene"
  ))
  expect_true(all(b$reversed[b$walk == "two" & b$name %in% c("b", "c")]))
})

test_that("blocks from a BED name a block read backwards with a leading -", {
  bed <- tempfile(fileext = ".bed")
  writeLines(c("one\t0\t100\tJ\t0\t.", "one\t100\t500\t-K\t0\t."), bed)
  b <- bandage_synteny_rows(circles3, walks = "one", blocks = bed)$blocks
  expect_equal(b$name, c("J", "K"))
  expect_equal(b$reversed, c(FALSE, TRUE))
})

test_that("synteny rows draw, rows in the order asked, whole genes bracketed", {
  s <- bandage_synteny_rows(
    circles3, walks = c("three", "one"), genes = genes3,
    joins = data.frame(walk = "three", at = 650, label = "joined")
  )
  expect_equal(s$rows$walk, c("three", "one"))
  expect_equal(sort(s$genes$name), c("geneX", "geneY"))
  p <- autoplot(s)
  expect_s3_class(p, "ggplot")
  expect_silent(ggplot2::ggplot_build(p))
  expect_error(bandage_synteny_rows(circles3, walks = "four"), "no walk named four")
})

test_that("a block shorter than `overlap` that lies whole in a gene is that gene's, and one that only meets it is not", {
  features <- data.frame(
    walk = "w", start = c(0, 100), end = c(100, 200), name = c("a", "b"),
    family = c("a", "b"), whole = TRUE
  )
  blocks <- data.frame(walk = "w", start = c(10, 95, 200, 50), end = c(30, 115, 210, 50), name = "x")
  expect_equal(
    as.character(block_classes(blocks, features, 30)$class),
    c("a whole", "no gene", "no gene", "no gene")
  )
})

test_that("no two genes of synteny rows share a colour, however many there are, and their legend wraps", {
  for (n in c(6, 14, 40)) {
    classes <- c(paste0("g", seq_len(n), " whole"), "no gene")
    expect_equal(anyDuplicated(synteny_fills(classes)), 0)
  }
  names <- paste0("s", 1:14)
  gfa <- tempfile(fileext = ".gfa")
  writeLines(c(
    paste0("S\t", names, "\t*\tLN:i:1200"),
    paste0("P\tw\t", paste0(names, "+", collapse = ","), "\t*")
  ), gfa)
  bed <- tempfile(fileext = ".bed")
  writeLines(sprintf("w\t%d\t%d\tgene%d", 0:13 * 1200, 0:13 * 1200 + 1100, 1:14), bed)
  p <- autoplot(bandage_synteny_rows(gfa, genes = bed))
  expect_equal(p$guides$guides$fill$params$nrow, 3)
})
