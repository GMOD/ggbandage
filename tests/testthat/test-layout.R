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

test_that("a stated key the drawing is made without warns, once, and a key left unset says nothing", {
  expect_no_warning(bandage_layout(pggb))
  expect_no_warning(bandage_layout(rgfa, layout = "anchored"))
  expect_warning(
    bandage_layout(pggb, walks = "K12#1", facet = "walk"),
    "facet.field splits by two or more lifted walks, and walks lifts 1: one drawing",
    fixed = TRUE
  )
  expect_warning(
    bandage_layout(pggb, layout = list(mode = "force", along = "nope")),
    "layout.along names no walk in the graph: laid out along K12#1#chr",
    fixed = TRUE
  )
  expect_warning(
    bandage_layout(pggb, frequencies = c(nope = 0.5)),
    "data.frequencies names 1 segment the graph does not hold, nope: unused",
    fixed = TRUE
  )
})

test_that("walks over overlapping links warn that their lengths count the shared bp twice, as a layout, folded or not, and as walk rows", {
  overlapping <- function(...) {
    gfa <- tempfile(fileext = ".gfa")
    writeLines(c(
      sprintf("S\t%s\t*\tLN:i:1000", c("a", "b", "c", "d")),
      sprintf("L\t%s\t+\t%s\t+\t500M", c("a", "b", "c", "a"), c("b", "c", "d", "d")),
      ...
    ), gfa)
    gfa
  }
  walked <- overlapping("W\tref\t0\tchr1\t0\t2500\t>a>b>c>d", "W\talt\t1\tc1\t0\t1500\t>a>d")
  said <- "2 walks cross links whose segments overlap by up to 500 bp, so lengths and positions along them count the shared sequence twice"
  expect_warning(bandage_layout(walked), said, fixed = TRUE)
  expect_warning(bandage_layout(walked, "anchored", transform = list(list(type = "fold", threshold = 100))), said, fixed = TRUE)
  expect_warning(bandage_walk_rows(walked), said, fixed = TRUE)
  expect_no_warning(bandage_layout(overlapping()))
})

test_that("another layout mode's key is a warning, and the layout draws without it", {
  expect_warning(
    g <- bandage_layout(rgfa, layout = list(mode = "anchored", engine = "stress")),
    "layout.engine is the force engine's, and layout.mode 'anchored' lays this graph out itself",
    fixed = TRUE
  )
  expect_equal(g$nodes[c("node", "x", "y")], bandage_layout(rgfa, layout = "anchored")$nodes[c("node", "x", "y")])
  expect_warning(
    bandage_layout(pggb, tubes = list(encoding = list(color = list(field = "walk")))),
    "tubes is not drawn under layout.mode 'force': tubes are a tube map's",
    fixed = TRUE
  )
})

test_that("walks named twice and names no walk has warn apart, the names in one warning", {
  said <- character()
  withCallingHandlers(
    bandage_layout(pggb, walks = c("K12#1", "K12#1", "nope", "nope2")),
    warning = function(w) {
      said <<- c(said, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_length(said, 2)
  expect_match(said[1], "no walk named nope, nope2; the graph has K12#1", fixed = TRUE)
  expect_equal(said[2], "walks[1].name names K12#1#chr, which walks[0] lifts: lifted once")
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

test_that("a force or stress layout is sized for the width and height it is fit to, and a compressed one for the width", {
  at <- function(width, height, ...) {
    g <- bandage_layout(rgfa, width = width, height = height, sites = list(small = list(show = TRUE)), ...)
    g$nodes[c("node", "x", "y")]
  }
  expect_false(identical(at(900, 800), at(1200, 800)))
  # the height decides which way a loop over other ink is turned, and no more
  expect_false(identical(at(1200, 160), at(1200, 800)))
  expect_false(identical(at(900, 800, layout = list(engine = "stress")), at(1200, 800, layout = list(engine = "stress"))))
  expect_false(identical(at(1200, 100, layout = list(engine = "stress")), at(1200, 800, layout = list(engine = "stress"))))
  expect_false(identical(at(900, 800, layout = list(spread = "compress")), at(1200, 800, layout = list(spread = "compress"))))
  expect_identical(at(1200, 300, layout = list(spread = "compress")), at(1200, 800, layout = list(spread = "compress")))
})

test_that("a row layout's rows are the px apart core lays them, in a pane as tall as they need", {
  g <- bandage_layout(pggb, layout = "samplerows")
  expect_true(g$meta$pixelRows)
  expect_equal(g$meta$scaleY, 1)
  expect_equal(diff(g$pane$y), 160)
  expect_equal(g$meta$spec$height, 160)
  expect_null(bandage_spec(ggplot2::autoplot(g))$height)
  coord <- ggplot2::autoplot(g)$coordinates
  expect_equal(coord$limits$y, g$pane$y)
  expect_equal(diff(g$pane$y) / diff(g$pane$x) * coord$ratio, 160 / 1000)
  # a walk with no node off the reference still has its row inside the panel
  expect_true(all(g$rows$y > g$pane$y[1] & g$rows$y < g$pane$y[2]))
  expect_equal(diff(bandage_layout(pggb, layout = "samplerows", height = 300)$pane$y), 300)
  expect_equal(diff(bandage_layout(pggb, layout = "anchored", walks = c("Sakai", "IAI39"), facet = "walk")$pane$y), 800)
})

test_that("with no height a layout's pane is as tall as its drawing needs at the width, from 160 px to 800", {
  flat <- bandage_layout(pggb)
  expect_equal(flat$meta$spec$height, 160)
  expect_equal(diff(flat$pane$y) * flat$meta$scaleY, 160)
  # 2 * 28 px of padding round the drawing at the scale the width fits it to
  rgfa <- test_path("testdata", "ecoli_rgfa_slice.gfa.gz")
  # the pane has room for the small variants whether or not it draws them
  g <- bandage_layout(rgfa, sites = list(small = list(show = TRUE)))
  expect_equal(bandage_layout(rgfa)$meta$spec$height, g$meta$spec$height)
  drawn <- diff(range(g$nodes$y)) * g$meta$scaleY
  expect_gt(g$meta$spec$height, drawn)
  expect_lt(g$meta$spec$height, drawn + 2 * 28 + 30)
  expect_null(bandage_spec(ggplot2::autoplot(g))$height)
  expect_equal(bandage_layout(pggb, height = 800)$meta$spec$height, 800)
  expect_equal(bandage_layout(pggb, walks = c("Sakai", "IAI39"), facet = "walk")$meta$spec$height, 800)
})

test_that("paths.show stripes each path and the key names its colour", {
  g <- bandage_layout(pggb, layout = "anchored", paths = list(show = TRUE))
  stripes <- g$nodes[g$nodes$mark == "stripe", ]
  expect_equal(g$path_key$path, c("K12", "Sakai", "CFT073", "NCTC86", "IAI39"))
  expect_true(all(startsWith(g$path_key$name, paste0(g$path_key$path, "#"))))
  expect_setequal(g$path_key$color, stripes$color)
  expect_equal(stripes$color, g$path_key$color[match(stripes$path, g$path_key$path)])
  expect_true(all(is.na(g$nodes$path[g$nodes$mark != "stripe"])))
  striped_links <- g$edges[g$edges$mark == "stripe", ]
  expect_equal(striped_links$color, g$path_key$color[match(striped_links$path, g$path_key$path)])
  key <- key_rows(g)
  named <- key[key$text %in% g$path_key$path, ]
  expect_equal(named$colour, g$path_key$color)
  expect_true(all(named$swatch == "swatch"))
  expect_equal(nrow(bandage_layout(pggb)$path_key), 0)
})

test_that("bubbles.show draws a halo along each bubble's nodes, under the graph, a tick over a small one, and names and keys them", {
  rgfa <- test_path("testdata", "ecoli_rgfa_slice.gfa.gz")
  expect_no_warning(g <- bandage_layout(rgfa, bubbles = list(show = TRUE)))
  expect_gt(nrow(g$halos), 0)
  expect_true(all(table(g$halos$stroke) >= 2))
  # a halo lies along its nodes: off the reference, which the position ramp
  # draws in pieces, every point of it is a point of a drawn node
  at <- function(d) paste(round(d$x, 6), round(d$y, 6))
  expect_gt(mean(at(g$halos) %in% at(g$nodes)), 0.5)
  expect_true(all(g$halos$x >= g$pane$x[1] & g$halos$x <= g$pane$x[2]))
  expect_true(all(g$halos$y >= g$pane$y[1] & g$halos$y <= g$pane$y[2]))
  names <- g$labels[g$labels$kind == "bubble", ]
  expect_gt(nrow(names), 0)
  expect_true(all(names$item %in% g$halos$bubble))
  expect_true(all(names$color == g$meta$halo$color))
  expect_true("halo" %in% g$graph_key$swatch)

  p <- ggplot2::autoplot(g)
  geoms <- vapply(p$layers, function(l) class(l$geom)[1], "")
  expect_equal(unname(geoms[1]), "GeomPath")
  built <- ggplot2::ggplot_build(p)
  halo <- built$data[[1]]
  expect_equal(nrow(halo), nrow(g$halos))
  expect_equal(unique(halo$colour), ink(g$meta$halo$color, g$meta$halo$alpha, "white"))
  expect_equal(unique(halo$linewidth), px_linewidth(g$meta$halo$width))
  texts <- unlist(lapply(built$data, function(d) if (!is.null(d$label)) d$label))
  expect_true(all(names$text %in% texts))

  small <- bandage_layout(pggb, bubbles = list(show = TRUE))
  expect_gt(nrow(small$halo_ticks), 0)
  expect_equal(nrow(small$halos), 0)
  ticks <- Filter(function(d) !is.null(d$xend) && nrow(d) == nrow(small$halo_ticks), ggplot2::ggplot_build(ggplot2::autoplot(small))$data)
  expect_gte(length(ticks), 1)
  expect_equal(range((ticks[[1]]$yend - ticks[[1]]$y) * small$meta$scaleY), c(6, 6))

  plain <- bandage_layout(rgfa)
  expect_equal(nrow(plain$halos), 0)
  expect_equal(nrow(plain$halo_ticks), 0)
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(plain)))
})

test_that("a plot makes its node and edge tables once, whatever its layers", {
  g <- bandage_layout(pggb)
  p <- ggplot2::autoplot(g)
  ggplot2::ggplot_build(p)
  kept <- attr(p$data, "bandage")$drawn
  expect_setequal(ls(kept), c("nodes", "edges"))
  expect_equal(kept$edges, edges_of(g))
  expect_equal(kept$nodes, nodes_of(g))
})

# a graph whose haplotype S#1#c carries a second copy of the reference's node 2
# as node 4, and T#1#c the same copy by way of a node of its own, 5
copies <- function(strand = ">", other_strand = strand) {
  seq <- function(n, base) strrep(base, n)
  there <- if (strand == ">") c(1, 2, 4, 3) else c(3, 4, 2, 1)
  other <- if (other_strand == ">") c(1, 2, 4, 5, 3) else c(3, 5, 4, 2, 1)
  path <- tempfile(fileext = ".gfa")
  writeLines(c(
    paste("S", 1:5, c(seq(100, "A"), seq(200, "C"), seq(100, "G"), seq(200, "T"), seq(20, "A")), sep = "\t"),
    paste("L", c(1, 2, 2, 4, 4, 5), "+", c(2, 3, 4, 3, 5, 3), "+", "0M", sep = "\t"),
    "W\tREF\t0\tc\t0\t400\t>1>2>3",
    paste0("W\tS\t1\tcs\t1000\t1600\t", paste0(strand, there, collapse = "")),
    paste0("W\tT\t1\tct\t5000\t5620\t", paste0(other_strand, other, collapse = ""))
  ), path)
  path
}

test_that("a haplotype's own gene is outlined on the nodes it walks off the reference", {
  gfa <- copies()
  own <- data.frame(contig = "S#1#cs", start = 1310, end = 1490, name = "copy2")
  g <- bandage_layout(gfa, data = list(reference = "REF"), haplotype_genes = own)
  expect_equal(g$genes$gene, "copy2")
  expect_equal(unique(g$exons$node), "4+")
  # by the contig alone, from a file, and on a haplotype the shared node is not anchored on
  bed <- tempfile(fileext = ".bed")
  writeLines("ct\t5310\t5490\tcopyT", bed)
  t <- bandage_layout(gfa, data = list(reference = "REF"), haplotype_genes = bed)
  expect_equal(t$genes$gene, "copyT")
  expect_equal(unique(t$exons$node), "4+")
  expect_equal(t$exons[c("x", "y")], g$exons[c("x", "y")])
})

test_that("a gene lands on the same bases whichever way its haplotype and the node's anchor read them", {
  # node 4's first 50 bp, which each walk has at one place or the other as it reads the node forwards or backwards.
  # The node is anchored on S, so a gene of T's is moved to S's contig
  at <- list(S = list(">" = 1300, "<" = 1250), T = list(">" = 5300, "<" = 5270))
  for (s in c(">", "<")) {
    for (t in c(">", "<")) {
      gfa <- copies(s, t)
      pin <- function(contig, start) {
        own <- data.frame(contig, start, end = start + 50, name = "x")
        bandage_layout(gfa, data = list(reference = "REF"), haplotype_genes = own)$exons
      }
      first <- pin("S#1#cs", at$S[[s]])
      expect_equal(unique(first$node), "4+")
      expect_equal(pin("T#1#ct", at$T[[t]])[c("node", "x", "y")], first[c("node", "x", "y")])
      far <- pin("T#1#ct", at$T[[if (t == ">") "<" else ">"]] + if (t == ">") 180 else -130)
      expect_false(isTRUE(all.equal(far[c("x", "y")], first[c("x", "y")])))
    }
  }
})

test_that("a contig's name alone says no haplotype where several have it, so its genes warn and are not drawn", {
  gfa <- copies()
  writeLines(sub("\tct\t", "\tcs\t", readLines(gfa)), gfa)
  draw <- function(contig) {
    own <- data.frame(contig, start = 1310, end = 1490, name = "copy2")
    bandage_layout(gfa, data = list(reference = "REF"), haplotype_genes = own)
  }
  expect_warning(g <- draw("cs"), "more than one haplotype in the graph has a contig named cs,", fixed = TRUE)
  expect_equal(NROW(g$genes), 0)
  expect_no_warning(named <- draw("S#1#cs"))
  expect_equal(named$genes$gene, "copy2")
})

test_that("a haplotype's gene on the reference's nodes is left to `genes`, and a file of other contigs warns", {
  gfa <- copies()
  on <- data.frame(contig = "S#1#cs", start = 1110, end = 1290, name = "copy1")
  expect_message(g <- bandage_layout(gfa, data = list(reference = "REF"), haplotype_genes = on), "left to `genes`: copy1", fixed = TRUE)
  expect_equal(NROW(g$genes), 0)
  off <- data.frame(contig = "chr9", start = 1, end = 9, name = "x")
  expect_warning(bandage_layout(gfa, data = list(reference = "REF"), haplotype_genes = off), "it has chr9")
  expect_error(bandage_layout(gfa, haplotype_genes = data.frame(contig = "c")), "no column start, end, name")
})
