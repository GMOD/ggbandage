pggb <- test_path("testdata", "ecoli_pggb_subgraph.gfa")
rgfa <- test_path("testdata", "ecoli_rgfa_slice.gfa.gz")
walk_file <- test_path("testdata", "ecoli_pggb.K12.walks.gz")
lifted <- c("K12#1#chr:1004500-1004961", "IAI39#1#chr:2249412-2249872")

# bandage-core folds a site that would draw under 2π node thicknesses, 37.7 px
# at the default 6 px, and leaves out its nodes. At the default 1000 by 800 px
# that is 18 nodes and 1 skip under 21 bp, the 1 bp alleles, the two-node site
# 13+,15+ and the skip 37; a thumbnail a fifth that size leaves out the same
# under 157 bp
thumbnail <- function(...) bandage_layout(pggb, ..., width = 200, height = 160)

drawn_keys <- function(plot, width, side = "top") {
  grDevices::pdf(NULL, width = width, height = 6)
  on.exit(grDevices::dev.off())
  gt <- ggplot2::ggplotGrob(plot)
  box <- gt$grobs[[which(gt$layout$name == paste0("guide-box-", side))]]
  find <- function(x) {
    if (inherits(x, "bandage_key_guide")) {
      return(x)
    }
    for (child in c(x$grobs, x$children)) {
      hit <- find(child)
      if (!is.null(hit)) {
        return(hit)
      }
    }
    NULL
  }
  key <- find(box)
  inches <- grid::convertHeight(grid::grobHeight(key), "inches", valueOnly = TRUE)
  room <- grid::convertWidth(grid::grobWidth(key), "inches", valueOnly = TRUE)
  grid::pushViewport(grid::viewport(width = grid::unit(room, "inches")))
  kids <- grid::makeContent(key)$children
  texts <- Filter(function(k) inherits(k, "text"), kids)
  list(labels = unname(vapply(texts, function(k) k$label, "")), inches = inches, room = room)
}

# The words of bandage-core's key in the order the key writes them: each
# entry's bold name, its words and the stretch under it
key_words <- function(g) {
  k <- key_rows(g)
  words <- c(rbind(k$strong, k$text, k$under))
  words[nzchar(words)]
}

test_that("the key is bandage-core's graph key: each lifted walk, what the lift fades, the thickness ends, the skip drawn", {
  g <- bandage_layout(pggb, walks = lifted, sites = list(small = list(show = TRUE)))
  k <- drawn_keys(ggplot2::autoplot(g), 8)
  expect_equal(k$labels, key_words(g))
  expect_equal(utils::head(k$labels, 3), c("K12", "IAI39", "other haplotypes"))
  expect_true(all(c("Node thickness", "skips part of K12 chr") %in% k$labels))
})

test_that("a skip's swatch is core's motif: its arch alone, as wide as core draws it", {
  g <- bandage_layout(pggb, walks = lifted, sites = list(small = list(show = TRUE)))
  skip <- key_rows(g)[key_rows(g)$text == "skips part of K12 chr", ]
  marks <- g$graph_key_marks[g$graph_key_marks$key == "deletion", ]
  expect_equal(skip$motif_px, g$graph_key$motifWidth[g$graph_key$key == "deletion"])
  expect_equal(swatch_px(skip$swatch, skip$motif_px), skip$motif_px)
  expect_equal(unique(marks$shape), "curve")
  expect_equal(skip$motif[[1]], marks)
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  drawn <- swatch_grob(skip, 6, grid::unit(0.5, "npc"))$children
  expect_equal(
    unname(vapply(drawn, function(grob) class(grob)[1], "")),
    "bandage_dots"
  )
})

test_that("under compress the key says lengths are not to scale", {
  note <- "lengths not to scale"
  g <- bandage_layout(pggb, walks = lifted, layout = list(spread = "compress"))
  expect_true(note %in% g$graph_key$text)
  expect_true(note %in% drawn_keys(ggplot2::autoplot(g), 8)$labels)
  plain <- bandage_layout(pggb, walks = lifted)
  expect_false(note %in% plain$graph_key$text)
  expect_false(note %in% drawn_keys(ggplot2::autoplot(plain), 8)$labels)
  unlifted <- bandage_layout(pggb, layout = list(spread = "compress"))
  expect_true(note %in% drawn_keys(ggplot2::autoplot(unlifted), 8)$labels)
})

test_that("no key line says what the drawing leaves out as too small, bare or faceted; the layout's meta says it", {
  bare <- thumbnail(walks = lifted)
  expect_equal(bare$meta$notDrawn, "18 nodes and 1 skip under 157 bp not drawn")
  expect_false(any(grepl("not drawn", bare$graph_key$text)))
  expect_false(any(grepl("not drawn", drawn_keys(ggplot2::autoplot(bare), 8)$labels)))
  faceted <- thumbnail(walks = lifted, facet = "walk")
  expect_false(any(grepl("not drawn", drawn_keys(ggplot2::autoplot(faceted), 8, "bottom")$labels)))
  drawn <- thumbnail(walks = lifted, sites = list(small = list(show = TRUE)))
  expect_equal(drawn$meta$notDrawn, "1 skip under 2 bp not drawn")
  full <- bandage_layout(pggb, walks = lifted)
  expect_equal(full$meta$notDrawn, "18 nodes and 1 skip under 21 bp not drawn")
  expect_equal(nrow(full$sites), 18)
})

test_that("small sites are left out by default and listed in the sites table, and sites.small.show draws every node", {
  hidden <- thumbnail(walks = lifted)
  expect_equal(hidden$meta$smallSites$mode, "hidden")
  expect_equal(nrow(hidden$sites), 18)
  expect_equal(hidden$sites$links[hidden$sites$nodes == ""], "37")
  expect_equal(hidden$sites$links[hidden$sites$nodes == "38+"], "50,51")
  expect_true(all(hidden$sites$refName == "K12#1#chr"))
  expect_false("38+" %in% hidden$nodes$node)
  expect_false(any(c(37, 50, 51) %in% hidden$edges$edge))
  drawn <- thumbnail(walks = lifted, sites = list(small = list(show = TRUE)))
  expect_null(drawn$meta$smallSites)
  expect_equal(nrow(drawn$sites), 0)
  expect_named(drawn$sites, names(hidden$sites))
  expect_true("38+" %in% drawn$nodes$node)
  expect_true(all(c(37, 50, 51) %in% drawn$edges$edge))
  expect_error(bandage_layout(pggb, sites = list(small = list(show = "ticks"))), "sites.small.show")
  expect_error(bandage_layout(pggb, small_sites = "nodes"), "small_sites")
})

test_that("nothing is drawn on a folded site: no node, link, arrowhead, label or exon outline, and no exon on a node only the lanes cross", {
  bed <- tempfile(fileext = ".bed")
  on.exit(unlink(bed))
  writeLines("chr\t1004670\t1004700\tgeneB\t0\t+", bed)
  folded <- function(g) unlist(strsplit(g$sites$nodes, ",", fixed = TRUE))
  lanes_only <- function(g) unlist(strsplit(g$sites$laneNodes, ",", fixed = TRUE))
  skips <- function(g) as.numeric(unlist(strsplit(g$sites$links, ",", fixed = TRUE)))
  outlined <- function(g) unique(exons_of(g, 2)$node)
  # a lifted lane across a folded site runs along it as one stroke, which
  # figure data gives the walk's own link there
  plain_links <- function(g) g$edges$edge[is.na(g$edges$walk)]
  for (walks in list(NULL, lifted)) {
    g <- thumbnail(walks = walks, genes = bed, labels = list(lengths = list(show = TRUE)))
    expect_length(folded(g), 18)
    expect_true("38+" %in% folded(g))
    expect_false(any(folded(g) %in% c(g$nodes$node, g$arrows$node, g$labels$item, outlined(g))))
    expect_false(any(skips(g) %in% c(plain_links(g), g$arrows$edge)))
    p <- ggplot2::autoplot(g)
    exon_layer <- which(vapply(p$layers, function(l) class(l$geom)[1] == "GeomBandageExons", TRUE))
    expect_equal(nrow(ggplot2::layer_data(p, exon_layer)), nrow(exons_of(g, 2)))
  }
  expect_true(all(c("29+", "30+") %in% lanes_only(g)))
  expect_false(any(lanes_only(g) %in% g$nodes$node))
  expect_false(any(lanes_only(g) %in% outlined(g)))
  expect_true("28+" %in% outlined(g))
  drawn <- thumbnail(walks = lifted, genes = bed, sites = list(small = list(show = TRUE)))
  # one box runs on over the nodes beside 28+, and is listed under it
  box <- range(exons_of(drawn, 2)$x[exons_of(drawn, 2)$node == "28+"])
  over <- drawn$nodes$x[drawn$nodes$node %in% c("29+", "30+") & drawn$nodes$mark == "node"]
  expect_gt(length(over), 0)
  expect_true(all(over >= box[1] & over <= box[2]))
})

test_that("an exon outline clears the lifted lanes on its node by bandage-core's inner width, drawn over the nodes", {
  bed <- tempfile(fileext = ".bed")
  on.exit(unlink(bed))
  writeLines("chr\t1004670\t1004700\tgeneB\t0\t+", bed)
  g <- thumbnail(walks = lifted, genes = bed)
  e <- exons_of(g, 2)
  lanes <- with(g$nodes[g$nodes$node %in% e$node, ], tapply(abs(offset) + width / 2, node, max))
  expect_true(any(g$nodes$offset[g$nodes$node %in% e$node] != 0))
  expect_true(all(e$inner > 2 * as.numeric(lanes[e$node])))
  expect_equal(e$width, e$inner + 4)
  p <- ggplot2::autoplot(g)
  geoms <- vapply(p$layers, function(l) class(l$geom)[1], "")
  expect_gt(which(geoms == "GeomBandageExons"), max(which(geoms == "GeomBandageNodes")))
})

# The thumbnail leaves out 18 of the 54 nodes and 37 of the 72 links: two
# links each of the 16 one-node sites, four of 13+,15+ and the skip, which
# drawn whole is too short on screen to arch and drawn as its plain link
test_that("printed, a layout counts the nodes and links it draws and says what it leaves out", {
  hidden <- thumbnail()
  expect_equal(
    utils::capture.output(print(hidden)),
    c(
      sprintf("<bandage_layout> 36 nodes and 35 links drawn, 1 panel(s), %s", hidden$meta$generator),
      '18 nodes and 1 skip under 157 bp not drawn; sites = list(small = list(show = TRUE)) draws the nodes'
    )
  )
  drawn <- thumbnail(sites = list(small = list(show = TRUE)))
  expect_equal(
    utils::capture.output(print(drawn)),
    c(
      sprintf("<bandage_layout> 54 nodes and 72 links drawn, 1 panel(s), %s", drawn$meta$generator),
      "1 skip under 2 bp not drawn"
    )
  )
})

test_that("the key wraps to the width the plot is drawn at", {
  g <- bandage_layout(pggb, walks = lifted)
  narrow <- drawn_keys(ggplot2::autoplot(g), 3)
  wide <- drawn_keys(ggplot2::autoplot(g), 10)
  expect_gt(narrow$inches, wide$inches)
  expect_lt(narrow$room, 3)
  expect_equal(narrow$labels, wide$labels)
})

test_that("a panel's key that would run past its right edge starts a new line", {
  k <- key_entry(text = strrep("w", 20), swatch = "swatch")[rep(1, 3), ]
  k$colour <- "#000000"
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(3, "inches")))
  g <- grid::makeContent(grid::gTree(keys = k, text = TRUE, cl = "bandage_keys"))
  bars <- Filter(function(c) inherits(c, "rect"), g$children)
  expect_length(unique(vapply(bars, function(b) as.character(b$y), "")), 3)
})

test_that("a thickness group's name starts a new line with its first entry, not ending the line before", {
  k <- rbind(
    key_entry(text = strrep("w", 20), swatch = "swatch"),
    key_entry(strong = "Node thickness"),
    key_entry(text = strrep("w", 20), swatch = "swatch")
  )
  k$colour <- "#000000"
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  lines <- function(inches) {
    grid::pushViewport(grid::viewport(width = grid::unit(inches, "inches")))
    on.exit(grid::popViewport())
    g <- grid::makeContent(grid::gTree(keys = k, text = TRUE, cl = "bandage_keys"))
    texts <- Filter(function(c) inherits(c, "text"), g$children)
    y <- vapply(texts, function(t) as.character(t$y), "")
    stats::setNames(match(y, unique(y)), vapply(texts, function(t) t$label, ""))
  }
  heading <- function(l) l[["Node thickness"]]
  after <- function(l) l[[3]]
  one <- lines(8)
  expect_equal(unname(one), c(1, 1, 1))
  wide <- width_px(grid::grobWidth(grid::textGrob(strrep("w", 20), gp = key_font))) + 23
  name <- width_px(grid::grobWidth(grid::textGrob("Node thickness", gp = key_bold)))
  split <- lines((6 + wide + 16 + name + 16 + wide - 10) / 96)
  expect_equal(heading(split), 2)
  expect_equal(after(split), 2)
})

repeat_gfa <- paste(
  "S\tv1\tAAAA", "S\tv2\tCC", "S\tv3\tGGG",
  "L\tv1\t+\tv2\t+\t0M", "L\tv2\t+\tv3\t+\t0M", "L\tv2\t+\tv1\t+\t0M",
  "W\tref\t0\tchr\t0\t9\t>v1>v2>v3", "W\tdup\t1\tchr\t0\t15\t>v1>v2>v1>v2>v3",
  sep = "\n"
)

test_that("a walk passing a node twice draws two threads there, and the key says so", {
  gfa <- tempfile(fileext = ".gfa")
  writeLines(repeat_gfa, gfa)
  g <- bandage_layout(gfa, walks = c("ref#0#chr", "dup#1#chr"), layout = list(engine = "stress"))
  p <- ggplot2::autoplot(g)
  v1 <- g$nodes[g$nodes$name == "v1" & !is.na(g$nodes$walk), ]
  threads <- tapply(v1$stroke, v1$lane, function(x) length(unique(x)))
  expect_equal(as.vector(threads), c(1, 2))
  expect_true("a thread per pass through a node" %in% drawn_keys(p, 8)$labels)
})

by_pass <- function(...) list("ref#0#chr", list(name = "dup#1#chr", encoding = list(color = list(field = "pass")), ...))

# The fills a walk-hued row draws between two offsets along its bar
row_fill <- function(rows, layout, label) {
  p <- ggplot2::autoplot(rows, hues = "walk", layout = layout)
  at <- which(vapply(p$layers, function(l) "ink" %in% names(l$data), TRUE))[1]
  bar <- p$layers[[at]]$data
  bar <- bar[rows$rows$label[bar$row + 1] == label, ]
  middle <- (bar$xmin + bar$xmax) / 2
  function(from, to) unique(toupper(bar$fill[middle > from & middle < to]))
}

test_that("a walk lifted by pass has each pass named on the graph in its colour, keyed, and its heads keyed", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(repeat_gfa, gfa)
  g <- bandage_layout(gfa, walks = by_pass(), layout = list(engine = "stress"))
  expect_equal(g$passes$text, c("pass 1 \u00b7 6 bp", "pass 2 \u00b7 6 bp"))
  expect_equal(c(g$passes$start, g$passes$end), c(0, 6, 6, 12))
  named <- g$labels[g$labels$kind == "pass", ]
  expect_equal(named$text, c("pass 1", "pass 2"))
  expect_equal(named$color, g$passes$color)
  p <- ggplot2::autoplot(g)
  drawn <- Filter(function(d) "label" %in% names(d) && nrow(d) > 0, ggplot2::ggplot_build(p)$data)
  expect_length(drawn, 1)
  expect_equal(drawn[[1]]$label, named$text)
  expect_equal(as.character(drawn[[1]]$colour), g$passes$color)
  keyed <- drawn_keys(p, 8)$labels
  expect_true(all(c(g$passes$text, "the way the walk runs") %in% keyed))
  layers <- vapply(p$layers, function(l) class(l$geom)[1], "")
  leaders <- ggplot2::layer_data(p, utils::tail(which(layers == "GeomSegment"), 1))
  expect_equal(c(leaders$xend, leaders$yend), c(named$x2, named$y2))
  expect_equal(as.character(leaders$colour), g$passes$color)
  dots <- ggplot2::layer_data(p, which(layers == "GeomPoint"))
  expect_equal(c(dots$x, dots$y), c(named$x2, named$y2))
  expect_equal(as.character(dots$colour), g$passes$color)
  heads <- key_rows(g)[key_rows(g)$swatch == "heads", ]
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  expect_s3_class(swatch_grob(heads, 6, grid::unit(0.5, "npc")), "segments")
})

test_that("the key draws no swatch for marks on the pane's edges", {
  expect_null(swatch_grob(key_entry(swatch = "overrun"), 0, grid::unit(0.5, "npc")))
})

# bandage-core draws 21 heads for the repeat lifted by pass, each marked halo as
# wider than its lane: since 32.0.0 a link draws no head of its own while a walk
# is lifted, so the two grey link heads are gone
test_that("a head the layout marks halo stands on a white halo drawn under every head, and figure data must say which", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(repeat_gfa, gfa)
  g <- bandage_layout(gfa, walks = by_pass(), layout = list(engine = "stress"))
  expect_equal(nrow(g$arrows), 21)
  expect_equal(sum(g$arrows$halo), 21)
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  drawn <- function(g) {
    p <- ggplot2::ggplot(g) + geom_bandage_arrows()
    b <- ggplot2::ggplot_build(p)
    grob <- GeomBandageArrow$draw_panel(b$data[[1]], b$layout$panel_params[[1]], b$layout$coord)
    grob$children
  }
  haloed <- drawn(g)
  expect_length(haloed, 2)
  expect_equal(haloed[[1]]$gp$col, "white")
  expect_equal(haloed[[1]]$gp$lwd, 3)
  expect_equal(length(unique(haloed[[1]]$id)), 21)
  expect_equal(length(unique(haloed[[2]]$id)), 21)
  g$arrows$halo <- logical(nrow(g$arrows))
  bare <- drawn(g)
  expect_length(bare, 1)
  expect_true(is.na(bare[[1]]$gp$col))
  g$arrows$halo <- NULL
  expect_error(drawn(g), "halo")
})

test_that("a walk's passes take the names given them, one name or many, and a graph where it steps no node twice the passes stated", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(repeat_gfa, gfa)
  named <- bandage_layout(
    gfa,
    walks = by_pass(passes = data.frame(start = c(0, 6), end = c(6, 12), name = c("first", "second"))),
    layout = list(engine = "stress")
  )
  expect_equal(named$labels$text[named$labels$kind == "pass"], c("first", "second"))
  expect_equal(named$passes$text, c("first \u00b7 6 bp", "second \u00b7 6 bp"))
  stated <- function(spans, names) {
    passes <- data.frame(spans, name = names)
    bandage_layout(pggb, walks = list(list(name = "K12", encoding = list(color = list(field = "pass")), passes = passes)))$passes
  }
  named_as <- function(passes) sub(" \u00b7 .*", "", passes$text)
  expect_equal(named_as(stated(data.frame(start = c(0, 200), end = c(200, 400)), c("a", "b"))), c("a", "b"))
  expect_equal(named_as(stated(data.frame(start = 0, end = 200), "only")), "only")
  numbered <- bandage_layout(
    gfa,
    walks = by_pass(passes = data.frame(pass = 0:1, name = c("first", "second"))),
    layout = list(engine = "stress")
  )
  expect_equal(numbered$passes$text, named$passes$text)
  expect_equal(nrow(bandage_layout(pggb, walks = "K12")$passes), 0)
  expect_error(bandage_layout(pggb, walks = list(list(walk = "K12"))), "walks\\[0\\]\\.walk is no key here")
})

test_that("the pass bar runs the bp core's bar does, for a walk whose record states no start too, along the walk", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(sub("\tdup\t1\tchr\t0\t15\t", "\tdup\t1\tchr\t*\t*\t", repeat_gfa, fixed = TRUE), gfa)
  g <- bandage_layout(gfa, walks = by_pass(), layout = list(engine = "stress"))
  expect_true(is.na(g$keys$start[g$keys$walk == "dup"]))
  expect_equal(g$pass_bars$bp, 15)
  expect_true(g$pass_bars$ownLengths)
  built <- ggplot2::ggplot_build(bandage_pass_bar(g))
  expect_equal(c(built$data[[1]]$xmin, built$data[[1]]$xmax), c(0, 15))
  expect_equal(built$plot$scales$get_scales("x")$name, "bp along dup")
})

test_that("the pass bar draws the walk in its own colour, each pass's stretches in the pass's, under a bracket and a name", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(repeat_gfa, gfa)
  g <- bandage_layout(gfa, walks = by_pass(), layout = list(engine = "stress"))
  built <- ggplot2::ggplot_build(bandage_pass_bar(g))
  ground <- built$data[[1]]
  expect_equal(c(ground$xmin, ground$xmax), c(0, 15))
  expect_equal(as.character(ground$fill), g$keys$stops[g$keys$walk == "dup"])
  stretches <- built$data[[2]]
  expect_equal(stretches$xmin, c(0, 6))
  expect_equal(stretches$xmax, c(6, 12))
  expect_equal(as.character(stretches$fill), g$passes$color)
  brackets <- built$data[[4]]
  expect_equal(brackets$x, c(0, 0, 6, 6, 6, 6, 12, 12))
  expect_equal(as.character(unique(brackets$colour)), g$passes$color)
  expect_equal(nrow(built$data[[3]]), 0)
  expect_equal(built$data[[5]]$label, g$passes$text)
  expect_equal(built$data[[5]]$x, c(3, 9))
  narrow <- ggplot2::ggplot_build(bandage_pass_bar(bandage_layout(gfa, walks = by_pass(), layout = list(engine = "stress"), width = 150)))
  expect_equal(narrow$data[[5]]$label, g$passes$text[1])
  expect_equal(built$plot$scales$get_scales("x")$name, "bp along dup")
  expect_error(bandage_pass_bar(bandage_layout(pggb, walks = "K12")), "lifts no walk")
})

test_that("the pass bar marks each pass's own stretches, dots the gaps between them and names the pass over its longest where the name has room", {
  runs <- data.frame(
    walk = "w", pass = c(0, 0, 1, 2, 0, 1, 2), color = c("a", "a", "b", "c", "a", "b", "c"),
    start = c(0, 50.5, 60, 100, 300, 310, 320), end = c(50, 60, 100, 102, 310, 320, 321)
  )
  passes <- data.frame(walk = "w", pass = 0:2, text = c("a", "a long name", "c"), color = c("a", "b", "c"))
  marks <- pass_marks(runs, passes, 600, "w", 1)
  expect_equal(marks$own$pass, c(0, 0, 1, 1, 2, 2))
  expect_equal(marks$own$start, c(0, 300, 60, 310, 100, 320))
  expect_equal(marks$own$end, c(60, 310, 100, 320, 102, 321))
  expect_equal(marks$between$start, c(60, 100, 102))
  expect_equal(marks$between$end, c(300, 310, 320))
  expect_equal(marks$between$color, c("a", "b", "c"))
  expect_equal(marks$names$text, c("a", "a long name"))
  expect_equal(marks$names$x, c(30, 80))
  expect_equal(pass_marks(runs[1, ], passes[1, ], 600, "w", 1)$names$x, 25)
  passes$text[1] <- strrep("w", 20)
  expect_equal(pass_marks(runs[1, ], passes[1, ], 600, "w", 1)$names$x, 20 * PASS_NAME_CHAR_PX / 2 + 2)
})

test_that("a walk-hued row of a walk lifted by pass takes each pass's colour where the threads do", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(repeat_gfa, gfa)
  g <- bandage_layout(gfa, walks = by_pass(), layout = list(engine = "stress"))
  fill <- row_fill(bandage_walk_rows(gfa), g, "dup#1")
  expect_equal(fill(0, 6), toupper(g$passes$color[1]))
  expect_equal(fill(6, 12), toupper(g$passes$color[2]))
  expect_equal(fill(12, 15), toupper(g$keys$stops[g$keys$field == "pass"]))
})

test_that("a row of a contig stored back to front finds its walk's passes by contig position", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(c(
    "S\ts1\t*\tLN:i:1000", "S\ts2\t*\tLN:i:500", "S\tr\t*\tLN:i:200",
    "S\tu\t*\tLN:i:3000", "S\ts5\t*\tLN:i:1000",
    "L\ts1\t+\ts2\t+\t0M", "L\ts2\t+\tr\t+\t0M", "L\tr\t+\tr\t+\t0M",
    "L\tr\t+\tu\t+\t0M", "L\tu\t+\ts5\t+\t0M",
    "P\tref#0#chr1\ts1+,s2+,r+,u+,s5+\t*", "P\thap#1#ctg\ts5-,u-,r-,r-,s2-,s1-\t*"
  ), gfa)
  g <- bandage_layout(gfa, walks = list(list(name = "hap#1", encoding = list(color = list(field = "pass")))))
  rows <- bandage_walk_rows(gfa, region = "chr1:1200-4500")
  # the bar reads hap's contig as stored, from contig 1000 up, so the
  # repeat's passes, contig 4000-4200 and 4200-4400, lie 3000-3400 along it
  expect_equal(rows$rows$contigStart[rows$rows$label == "hap"], 1000)
  fill <- row_fill(rows, g, "hap")
  own <- toupper(g$keys$stops[g$keys$field == "pass"])
  expect_equal(fill(10, 2990), own)
  expect_equal(fill(3010, 3190), toupper(g$passes$color[1]))
  expect_equal(fill(3210, 3390), toupper(g$passes$color[2]))
  expect_equal(fill(3410, 3890), own)
})

test_that("pass stretches a hairline apart join, and those of another pass or further apart do not", {
  runs <- data.frame(
    walk = "w", pass = c(0, 0, 0, 1, 1), color = c("a", "a", "a", "b", "b"),
    start = c(0, 11, 40, 51, 60), end = c(10, 20, 50, 59, 70)
  )
  joined <- joined_runs(runs, 2)
  expect_equal(joined$start, c(0, 40, 51))
  expect_equal(joined$end, c(20, 50, 70))
  expect_equal(joined$pass, c(0, 0, 1))
})

placed_keys <- function(plot, width, height) {
  grDevices::pdf(NULL, width = width, height = height)
  on.exit(grDevices::dev.off())
  print(plot)
  grid::grid.force()
  found <- grid::grid.ls(print = FALSE, view = TRUE, fullNames = TRUE)
  names_of <- function(path) {
    sub("^[a-zA-Z]+\\[(.*)\\]$", "\\1", strsplit(path, "::", fixed = TRUE)[[1]])
  }
  at <- which(startsWith(found$name, "text[") & grepl("guide-box-top", found$gPath))
  do.call(rbind, lapply(at, function(i) {
    text <- grid::grid.get(do.call(grid::gPath, as.list(c(names_of(found$gPath[i]), names_of(found$name[i])))))
    grid::seekViewport(do.call(grid::vpPath, as.list(names_of(found$vpPath[i])[-1])))
    at <- grid::deviceLoc(text$x, text$y, valueOnly = TRUE)
    wide <- grid::convertWidth(grid::grobWidth(text), "inches", valueOnly = TRUE)
    data.frame(label = text$label, left = at$x, right = at$x + wide, y = at$y)
  }))
}

test_that("the key sits at the plot's top left and wraps inside it at any size", {
  gfa <- tempfile(fileext = ".gfa")
  writeLines(paste(repeat_gfa, "W\tthird\t1\tchr\t0\t9\t>v1>v2>v3", sep = "\n"), gfa)
  three <- bandage_layout(gfa, walks = c("ref#0#chr", "dup#1#chr", "third#1#chr"), layout = list(engine = "stress"))
  one <- bandage_layout(pggb, walks = lifted[1])
  for (g in list(one, three)) {
    want <- key_words(g)
    for (width in c(4, 9, 12)) {
      for (height in c(3, 6)) {
        k <- placed_keys(ggplot2::autoplot(g), width, height)
        expect_setequal(k$label, want)
        expect_lt(min(k$left), 1.1)
        expect_lte(max(k$right), width)
        expect_gt(max(k$y), height - 0.3)
      }
    }
  }
  expect_gt(length(unique(placed_keys(ggplot2::autoplot(three), 4, 3)$y)), 1)
})

# Where the words of each key drawn on a page start and end, in inches
key_words_drawn <- function(draw, width, height) {
  grDevices::pdf(NULL, width = width, height = height)
  on.exit(grDevices::dev.off())
  draw()
  grid::grid.force()
  found <- grid::grid.ls(print = FALSE, view = TRUE, fullNames = TRUE)
  names_of <- function(path) {
    sub("^[a-zA-Z_]+\\[(.*)\\]$", "\\1", strsplit(path, "::", fixed = TRUE)[[1]])
  }
  at <- which(startsWith(found$name, "text[") & grepl("bandage_key_guide", found$gPath))
  do.call(rbind, lapply(at, function(i) {
    text <- grid::grid.get(do.call(grid::gPath, as.list(c(names_of(found$gPath[i]), names_of(found$name[i])))))
    grid::seekViewport(do.call(grid::vpPath, as.list(names_of(found$vpPath[i])[-1])))
    at <- grid::deviceLoc(text$x, text$y, valueOnly = TRUE)
    wide <- grid::convertWidth(grid::grobWidth(text), "inches", valueOnly = TRUE)
    data.frame(label = text$label, left = at$x, right = at$x + wide, y = at$y)
  }))
}

expect_keys_in_columns <- function(draw, want, columns, width = 12, height = 4) {
  k <- key_words_drawn(draw, width, height)
  expect_equal(nrow(k), columns * length(want))
  column <- floor(k$left / (width / columns))
  for (i in seq_len(columns)) {
    mine <- k[column == i - 1, ]
    expect_setequal(mine$label, want)
    expect_lte(max(mine$right), i * width / columns)
  }
}

test_that("plots side by side each wrap their key in their own column", {
  g <- bandage_layout(pggb, walks = lifted)
  p <- ggplot2::autoplot(g)
  want <- key_words(g)
  test_that("in a patchwork", {
    skip_if_not_installed("patchwork")
    for (n in 2:3) {
      row <- patchwork::wrap_plots(rep(list(p), n), nrow = 1)
      expect_keys_in_columns(function() print(row), want, n)
      collected <- row + patchwork::plot_layout(guides = "collect")
      expect_keys_in_columns(function() print(collected), want, n)
    }
  })
  test_that("in cells of a grid", {
    for (n in 2:3) {
      row <- gtable::gtable_row("row", rep(list(ggplot2::ggplotGrob(p)), n), height = grid::unit(1, "npc"))
      expect_keys_in_columns(function() grid::grid.draw(row), want, n)
    }
  })
})

test_that("faceted plots side by side each wrap the key under them in their own column", {
  skip_if_not_installed("patchwork")
  p <- ggplot2::autoplot(bandage_layout(pggb, walks = lifted, facet = "walk"))
  alone <- key_words_drawn(function() print(p), 12, 4)
  row <- patchwork::wrap_plots(p, p, nrow = 1)
  expect_keys_in_columns(function() print(row), alone$label, 2, width = 9)
})

test_that("only a plot with a key fills its cell of a patchwork, and one without lines its panel up", {
  skip_if_not_installed("patchwork")
  p <- ggplot2::autoplot(bandage_layout(pggb, walks = lifted))
  pdf(NULL)
  on.exit(dev.off())
  expect_true(is.matrix(ggplot2::ggplotGrob(p)$respect))
  expect_s3_class(patchwork:::plot_table(p, "auto"), "patchgrob")
  bare <- patchwork:::plot_table(p + ggplot2::guides(bandage_keys = "none"), "auto")
  expect_false(inherits(bare, "patchgrob"))
  expect_true(isTRUE(bare$respect))
})

test_that("a walk row lifted in one flat colour gets a swatch of it", {
  g <- bandage_layout(pggb, walks = lifted)
  rows <- bandage_walk_rows(pggb)
  s <- row_swatches(rows$rows, g)
  expect_equal(s$colour, g$keys$color[match(rows$rows$name[s$row + 1], g$keys$name)])
  expect_length(s$row, 2)
  expect_equal(nrow(row_swatches(rows$rows, NULL)), 0)
})

# The edges autoplot() paints over the nodes, or under them, which its layers
# over or under them draw between them
painted_edges <- function(g, over) {
  picked <- geom_bandage_edges(data = g, over_nodes = over)$data
  p <- ggplot2::autoplot(g)
  at <- which(vapply(p$layers, function(l) identical(l$bandage_rows$over_nodes, over), TRUE))
  expect_equal(sum(vapply(at, function(i) nrow(ggplot2::layer_data(p, i)), 1)), nrow(picked))
  unique(picked$edge)
}

test_that("a link turning strand against the reference is painted over the nodes with the skips, and the rest under them", {
  g <- bandage_layout(pggb, sites = list(small = list(show = TRUE)))
  skips <- unique(g$edges$edge[g$edges$deletion])
  plain <- unique(g$edges$edge[!g$edges$deletion])
  expect_gt(length(skips), 0)
  painted <- function(g, over) painted_edges(g, over)
  expect_setequal(painted(g, TRUE), skips)
  expect_setequal(painted(g, FALSE), plain)
  g$edges$turn <- g$edges$edge == plain[1]
  expect_setequal(painted(g, TRUE), c(skips, plain[1]))
  expect_setequal(painted(g, FALSE), plain[-1])
  g$edges$turn <- NULL
  expect_error(painted(g, TRUE), "turn")
})

# The reference steps B against its id; alt joins A to C against C's, a link
# bandage-core paints over the nodes for turning strand against the reference.
# The force layout opens the inversion's loop, so links 0 and 1 lie clear of the
# nodes and are painted under them.
test_that("figure data's turn puts a link turning strand against the reference over the nodes", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(c(
    "S\tA\tAAAA", "S\tB\tCCCC", "S\tC\tGGGG",
    "L\tA\t+\tB\t-\t0M", "L\tB\t-\tC\t+\t0M", "L\tA\t+\tC\t-\t0M",
    "W\tref\t0\tchr\t0\t12\t>A<B>C", "W\talt\t1\tchr\t0\t8\t>A<C"
  ), gfa)
  g <- bandage_layout(gfa, sites = list(small = list(show = TRUE)))
  expect_equal(unique(g$edges$edge[g$edges$turn]), 2)
  expect_false(any(g$edges$along))
  expect_equal(unique(geom_bandage_edges(data = g, over_nodes = TRUE)$data$edge), 2)
  expect_setequal(unique(geom_bandage_edges(data = g, over_nodes = FALSE)$data$edge), c(0, 1))
})

# bandage-core paints a plain link over the nodes where their ink would hide
# it: on the rGFA slice's anchored layout, link 201's ends lie apart along them
test_that("a plain link figure data marks along is painted over the nodes, and figure data must say which", {
  g <- bandage_layout(rgfa, layout = "anchored")
  expect_equal(unique(g$edges$edge[g$edges$along]), 201)
  expect_false(any(with(g$edges[g$edges$edge == 201, ], deletion | turn)))
  painted <- function(g, over) painted_edges(g, over)
  expect_true(201 %in% painted(g, TRUE))
  expect_false(201 %in% painted(g, FALSE))
  g$edges$along <- NULL
  expect_error(painted(g, TRUE), "along")
})

# A lift fades what is off its walks. bandage-core paints those rows opaque
# into one layer under everything else and lays the layer down once at its
# alpha: over the background, each faded row opaque in its colour mixed with
# the background, drawn before every row the lift keeps
test_that("what a lift fades is drawn first, one layer under the rest, opaque in its colour mixed with the background", {
  g <- bandage_layout(pggb, walks = lifted, sites = list(small = list(show = TRUE)))
  faded <- sum(!g$nodes$lifted)
  expect_length(unique(g$nodes$node[!g$nodes$lifted]), 45)
  expect_equal(sum(!g$edges$lifted), 16)
  expect_equal(unique(g$nodes$fade[!g$nodes$lifted]), 0.3)
  p <- ggplot2::autoplot(g)
  tagged <- vapply(p$layers, function(l) if (is.null(l$bandage_rows$lifted)) NA else l$bandage_rows$lifted, TRUE)
  expect_lt(max(which(tagged %in% FALSE)), min(which(tagged %in% TRUE)))
  layer_rows <- function(i) nrow(ggplot2::layer_data(p, i))
  nodes <- which(vapply(p$layers, function(l) inherits(l$geom, "GeomBandageNodes"), TRUE))
  faded_nodes <- intersect(nodes, which(tagged %in% FALSE))
  expect_equal(sum(vapply(faded_nodes, layer_rows, 1)), faded)
  n <- do.call(rbind, lapply(faded_nodes, function(i) {
    d <- ggplot2::layer_data(p, i)
    if (nrow(d)) d[c("colour", "alpha", "fade")]
  }))
  expect_equal(unique(drawn_ink(n$colour, n$alpha, n$fade, "white")), ink("#a0a0a0", 0.3, "white"))
  heads <- g
  heads$arrows$lifted[1] <- FALSE
  heads$arrows$fade[1] <- 0.3
  h <- geom_bandage_arrows(data = heads, lifted = FALSE)$data
  expect_equal(drawn_ink(h$color, h$alpha, h$fade, "white"), ink(g$arrows$color[1], 0.3 * g$arrows$alpha[1], "white"))
})

test_that("a colour mapped with aes() fades after the scale maps it, as core fades its own", {
  g <- bandage_layout(pggb, walks = lifted, sites = list(small = list(show = TRUE)))
  p <- ggplot2::ggplot(g) + geom_bandage_nodes(ggplot2::aes(colour = depth), lifted = FALSE) + scale_colour_bandage_depth()
  d <- ggplot2::layer_data(p)
  expect_equal(nrow(d), sum(!g$nodes$lifted))
  depth <- geom_bandage_nodes(data = g, lifted = FALSE)$data$depth
  limits <- range(g$nodes$depth[!g$nodes$lifted])
  scaled <- core_colours(list(scheme = "depth", domainMin = limits[1], domainMax = limits[2]), depth)
  expect_equal(toupper(d$colour), toupper(scaled))
  expect_equal(drawn_ink(d$colour, d$alpha, d$fade, "white"), ink(scaled, 0.3, "white"))
})

test_that("a lane's link draws in its walk's colour, offset like its lane", {
  g <- bandage_layout(pggb, walks = lifted)
  d <- ggplot2::layer_data(ggplot2::ggplot(g) + geom_bandage_edges(over_nodes = FALSE, lifted = TRUE))
  lane <- toupper(d$colour) %in% toupper(g$keys$color)
  expect_true(any(lane))
  expect_true(all(is.finite(d$slide_x[lane]) & is.finite(d$slide_y[lane])))
  expect_true(any(abs(d$slide_x[lane]) + abs(d$slide_y[lane]) > 0))
})

test_that("walk-hued rows take their walk's flat colour, and need a layout", {
  g <- bandage_layout(pggb, walks = lifted)
  rows <- bandage_walk_rows(pggb)
  b <- ggplot2::ggplot_build(ggplot2::autoplot(rows, hues = "walk", layout = g))
  fills <- unique(unlist(lapply(b$data, function(d) d$fill)))
  expect_true(all(toupper(row_swatches(rows$rows, g)$colour) %in% toupper(fills)))
  expect_error(ggplot2::autoplot(rows, hues = "walk"), "layout")
})

test_that("walk-hued rows run a walk's progress ramp from the bar's start to its end", {
  progress <- lapply(lifted, function(w) list(name = w, encoding = list(color = list(field = "progress"))))
  g <- bandage_layout(pggb, walks = progress)
  rows <- bandage_walk_rows(pggb)
  key <- row_inks(rows$rows, g)$key
  expect_equal(sum(!is.na(key)), 2)
  expect_equal(nrow(row_swatches(rows$rows, g)), 0)
  p <- ggplot2::autoplot(rows, hues = "walk", layout = g)
  at <- which(vapply(p$layers, function(l) "position" %in% names(l$data), TRUE))
  bar <- p$layers[[at]]$data
  bar <- bar[bar$row == 0, ]
  stops <- strsplit(g$keys$stops[key[1]], ",")[[1]]
  near <- function(a, b) max(abs(grDevices::col2rgb(a) - grDevices::col2rgb(b))) < 8
  expect_true(near(bar$fill[1], stops[1]))
  expect_true(near(bar$fill[nrow(bar)], stops[length(stops)]))
})

test_that("bandage-core runs a row's ramp over the stretch of contig its walk is lifted on, past the bar's flanks", {
  layout <- list(keys = data.frame(
    name = "a#1#c", walk = "a", color = "", stops = "#000000,#ffffff", field = "progress",
    contig = "c", start = 100, end = 300
  ))
  rows <- data.frame(name = "a#1#c", bp = 100, contig = "c", contigStart = 150)
  forward <- row_inks(rows, layout, c(0L, 0L), c(0, 100))$colour
  rows$contig <- "elsewhere"
  expect_equal(row_inks(rows, layout, c(0L, 0L), c(0, 100))$colour, c("#000000", "#ffffff"))
  rows$contig <- NA
  rows$contigStart <- NA
  expect_equal(row_inks(rows, layout, c(0L, 0L), c(0, 100))$colour, c("#000000", "#ffffff"))
  lightness <- function(colour) sum(grDevices::col2rgb(colour))
  expect_gt(lightness(forward[1]), 0)
  expect_lt(lightness(forward[2]), 3 * 255)
  expect_lt(lightness(forward[1]), lightness(forward[2]))
})

test_that("a walk file cut with context starts each row's ramp where the drawing's reaches its flank", {
  region <- "chr:1004650-1004800"
  g <- bandage_layout(walk_file, region = region, context = 100, walks = list(
    list(name = "K12", encoding = list(color = list(field = "progress")))
  ))
  rows <- bandage_walk_rows(walk_file, region, context = 100)
  key <- row_inks(rows$rows, g)$key
  r <- which(!is.na(key))[1]
  stops <- strsplit(g$keys$stops[key[r]], ",")[[1]]
  ends <- row_inks(rows$rows, g, rows$rows$row[c(r, r)], c(0, rows$rows$bp[r]))$colour
  lightness <- function(colour) sum(grDevices::col2rgb(colour))
  expect_lt(lightness(ends[1]), lightness(stops[1]) - 10)
  expect_gt(lightness(ends[2]), lightness(stops[length(stops)]) + 10)
})

test_that("blocks past the three filled ones are keyed", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  ref <- paste0("r", 0:4)
  writeLines(c(
    paste0("S\t", ref, "\t", strrep("A", 1000)),
    paste0("S\ts", 1:4, "\t", strrep("C", 10)),
    paste0("S\tt", 1:4, "\t", strrep("G", 200)),
    paste0("L\tr", 0:3, "\t+\ts", 1:4, "\t+\t0M"), paste0("L\ts", 1:4, "\t+\tr", 1:4, "\t+\t0M"),
    paste0("L\tr", 0:3, "\t+\tt", 1:4, "\t+\t0M"), paste0("L\tt", 1:4, "\t+\tr", 1:4, "\t+\t0M"),
    paste0("P\tref#0#chr\t", paste0(c(rbind(ref[1:4], paste0("s", 1:4))), "+", collapse = ","), ",r4+\t*"),
    paste0("P\t", c("a#1#c", "b#1#c"), "\t", paste0(c(rbind(ref[1:4], paste0("t", 1:4))), "+", collapse = ","), ",r4+\t*")
  ), gfa)
  rows <- bandage_walk_rows(gfa)
  expect_equal(sort(unique(rows$blocks$letter)), LETTERS[1:4])
  colours <- ggplot2::ggplot_build(ggplot2::autoplot(rows))$plot$scales$get_scales("colour")
  expect_true(any(startsWith(colours$get_breaks(), "more shared blocks")))
})

test_that("bandage-core finds a row's key by the walk's name without the cut's range", {
  rows <- data.frame(
    name = c("a#1#c:0-10", "b#1#c"), bp = 10, contig = "c", contigStart = 0
  )
  keys <- data.frame(
    name = "a#1#c:5-9", walk = "a", color = "#123456", stops = "#123456", field = "walk",
    contig = "c", start = 5, end = 9
  )
  expect_equal(row_inks(rows, list(keys = keys))$key, c(1L, NA))
  expect_equal(row_inks(rows, NULL)$key, c(NA_integer_, NA_integer_))
})

ramp_rows <- function(walk) {
  gfa <- tempfile(fileext = ".gfa")
  writeLines(c(
    paste0("S\t", 1:4, "\t", strrep(c("A", "C", "G", "T"), c(10, 500, 500, 10))),
    "L\t1\t+\t2\t+\t0M", "L\t2\t+\t3\t+\t0M", "L\t3\t+\t4\t+\t0M", "L\t1\t+\t4\t+\t0M",
    "P\tref#0#chr\t1+,2+,3+,4+\t*", paste0("P\ta#1#c\t", walk, "\t*")
  ), gfa)
  progress <- lapply(c("ref#0#chr", "a#1#c"), function(w) list(name = w, encoding = list(color = list(field = "progress"))))
  g <- bandage_layout(gfa, walks = progress, layout = list(engine = "stress"))
  rows <- bandage_walk_rows(gfa, region = "chr:20-1000")
  unlink(gfa)
  list(rows = rows, plot = ggplot2::autoplot(rows, hues = "walk", layout = g))
}

test_that("walk-hued rows run the ramp along a contig stored back to front as they read it, from its start", {
  ends <- function(walk) {
    r <- ramp_rows(walk)
    at <- which(vapply(r$plot$layers, function(l) "position" %in% names(l$data), TRUE))
    bar <- r$plot$layers[[at]]$data
    bar <- bar[bar$row == r$rows$rows$row[r$rows$rows$name == "a#1#c"], ]
    vapply(bar$fill[c(1, nrow(bar))], function(colour) sum(grDevices::col2rgb(colour)), 0)
  }
  back <- ends("4-,3-,2-,1-")
  expect_false(diff(back) == 0)
  expect_equal(sign(diff(ends("1+,2+,3+,4+"))), sign(diff(back)))
})

test_that("walk-hued rows draw a progress ramp for a walk with no bp in the region", {
  r <- ramp_rows("1+,4+")
  expect_equal(r$rows$rows$bp[r$rows$rows$name == "a#1#c"], 0)
  expect_no_error(ggplot2::ggplot_build(r$plot))
})

test_that("walk-hued rows outline blocks and leave their fill to the walk", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(c(
    paste0("S\t", 1:4, "\t", strrep(c("A", "A", "A", "C"), c(1000, 10, 1000, 200))),
    "L\t1\t+\t2\t+\t0M", "L\t2\t+\t3\t+\t0M", "L\t1\t+\t4\t+\t0M", "L\t4\t+\t3\t+\t0M",
    "P\tref#0#chr\t1+,2+,3+\t*", "P\ta#1#c\t1+,4+,3+\t*", "P\tb#1#c\t1+,4+,3+\t*"
  ), gfa)
  g <- bandage_layout(gfa, walks = c("ref#0#chr", "a#1#c", "b#1#c"), layout = list(engine = "stress"))
  rows <- bandage_walk_rows(gfa)
  expect_gt(nrow(rows$blocks), 0)
  b <- expect_no_warning(ggplot2::ggplot_build(ggplot2::autoplot(rows, hues = "walk", layout = g)))
  fills <- toupper(unlist(lapply(b$data, function(d) as.character(d$fill))))
  expect_false(any(fills %in% c("#D4785F", "#D9A94E", "#C98AA3", "#E8E8E8")))
})

test_that("walk-hued rows keep each bar unbroken, and strip it grey where it runs on the reference", {
  g <- bandage_layout(pggb, walks = lifted)
  rows <- bandage_walk_rows(pggb)
  p <- ggplot2::autoplot(rows, hues = "walk", layout = g)
  at <- which(vapply(p$layers, function(l) all(c("key", "kind", "xmin") %in% names(l$data)), TRUE))
  plain <- p$layers[[at]]$data
  drawn <- ggplot2::layer_data(p, at)
  swatch <- row_swatches(rows$rows, g)
  off <- startsWith(plain$key, "grey above") & plain$row %in% swatch$row
  expect_true(any(off))
  expect_true(all(is.na(drawn$colour[off])))
  bar <- p$layers[[which(vapply(p$layers, function(l) "position" %in% names(l$data), TRUE))]]$data
  hued <- bar$row %in% swatch$row
  expect_true(any(hued & bar$kind == "off the reference's path"))
  expect_equal(
    toupper(bar$fill[hued]),
    toupper(swatch$colour[match(bar$row[hued], swatch$row)])
  )
  strips <- p$layers[[which(vapply(p$layers, function(l) identical(l$aes_params$fill, STRIP_FILL), TRUE))]]$data
  on <- bar[bar$kind == "on the reference's path" & bar$row > 0, ]
  expect_equal(paste(strips$row, strips$xmin), paste(on$row, on$xmin))
  legend <- p$scales$get_scales("colour")$guide$params$override.aes$fill
  expect_equal(legend[1], STRIP_FILL)
})

test_that("faceted, each panel draws its own walk's bar", {
  g <- bandage_layout(pggb, walks = lifted, facet = "walk")
  expect_equal(levels(keys_of(g)$panel), c("K12", "IAI39"))
})

test_that("faceted, a panel's bar stands above the panel's top edge, off the drawing, at any size", {
  g <- bandage_layout(pggb, walks = lifted, facet = "walk")
  p <- ggplot2::autoplot(g)
  expect_identical(p$coordinates$clip, "off")
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  bar <- function(text) {
    key <- GeomBandageKey$draw_panel(transform(keys_of(g)[1, ], ink = colour), NULL, NULL, text = text)
    rect <- Filter(function(c) inherits(c, "rect"), grid::makeContent(key)$children)[[1]]
    grid::convertY(rect$y, "inches", valueOnly = TRUE) - grid::convertY(grid::unit(1, "npc"), "inches", valueOnly = TRUE)
  }
  expect_gt(bar(FALSE) - 4 / 96, 0)
  expect_lt(bar(TRUE), 0)
})

test_that("faceted, one key below the panels names the shading, then the graph's key", {
  g <- bandage_layout(pggb, walks = lifted, facet = "walk")
  expect_equal(ggplot2::autoplot(g)$theme$legend.location, "plot")
  guide <- ggplot2::autoplot(g)$guides$guides$bandage_keys
  expect_equal(guide$params$position, "bottom")
  expect_equal(guide$params$grob$keys$text, c("each walk, start to end", key_rows(g)$text))
  expect_true("other haplotypes" %in% g$graph_key$text)
  expect_false(any(nzchar(g$graph_key$strong)))
})

test_that("faceted, the key says what the panels' ramps run over, and names ramps that differ in words", {
  shaded <- function(...) {
    g <- bandage_layout(pggb, facet = "walk", walks = lapply(list(...), function(color) {
      list(name = color$walk, encoding = list(color = color[names(color) != "walk"]))
    }))
    shade_entries(g)[c("text", "swatch")]
  }
  by_position <- shaded(list(walk = lifted[1], field = "position"), list(walk = lifted[2], field = "position"))
  expect_equal(by_position$text, "position on K12 chr")
  expect_equal(by_position$swatch, "scale")
  apart <- shaded(
    list(walk = lifted[1], field = "progress", scale = list(scheme = "blue")),
    list(walk = lifted[2], field = "progress", scale = list(scheme = "red"))
  )
  expect_equal(apart$text, "each panel's bar: each walk, start to end")
  expect_equal(apart$swatch, "")
})

test_that("faceted over a region, the key says the ramps run across it", {
  contig <- tempfile(fileext = ".gfa")
  writeLines(c(
    "H\tVN:Z:1.1", sprintf("S\ts%d\t*\tLN:i:1000", 1:5), sprintf("L\ts%d\t+\ts%d\t+\t0M", 1:4, 2:5),
    "L\ts2\t+\ts4\t+\t0M",
    "W\tref\t0\tchr1\t0\t5000\t>s1>s2>s3>s4>s5", "W\talt\t0\tchr1\t0\t4000\t>s1>s2>s4>s5"
  ), contig)
  over <- function(...) shade_entries(bandage_layout(contig, walks = c("ref", "alt"), facet = "walk", ...))$text
  expect_equal(over(), "each walk, start to end")
  expect_equal(over(region = "chr1:1,001-4,000"), "each walk, across the region")
})

# R walks three reference nodes; A leaves it for a 75 kb loop the cut did not
# load, a placeholder, and comes back
unloaded_gfa <- paste(
  "S\tr1\t*\tLN:i:20000", "S\tr2\t*\tLN:i:30000", "S\tr3\t*\tLN:i:25000",
  "S\tp1\t*\tLN:i:75000\tnl:i:1",
  "L\tr1\t+\tr2\t+\t0M", "L\tr2\t+\tr3\t+\t0M", "L\tr1\t+\tp1\t+\t0M", "L\tp1\t+\tr3\t+\t0M",
  "W\tR\t0\tchr\t0\t75000\t>r1>r2>r3", "W\tA\t1\tchr\t0\t120000\t>r1>p1>r3",
  sep = "\n"
)

test_that("walk rows draw a stretch the cut did not load hollow, key it as the graph does and say its row is not compared", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(unloaded_gfa, gfa)
  w <- bandage_walk_rows(gfa)
  expect_equal(as.character(w$runs$kind[w$runs$row == 1]), c("on the reference's path", "abridged", "on the reference's path"))
  expect_equal(w$rows$readout, c("75 kb", "120 kb (+45 kb) \u00b7 not compared"))
  expect_equal(w$rows$line, c("75 kb", "120 kb (+45 kb) \u00b7 not compared"))
  g <- bandage_layout(gfa, walks = c("R", "A"))
  expect_equal(c(w$abridged$fill, w$abridged$rim), c(g$meta$inks$placeholderFill, g$meta$inks$placeholderRim))
  built <- ggplot2::ggplot_build(autoplot(w))
  boxed <- Filter(function(d) nrow(d) == 1 && !is.na(d$colour[1]) && "xmin" %in% names(d), built$data)
  hollow <- Filter(function(d) "fill" %in% names(d), boxed)
  expect_length(hollow, 1)
  expect_equal(c(hollow[[1]]$xmin, hollow[[1]]$xmax), c(20000, 95000), tolerance = 0.01)
  expect_equal(as.character(hollow[[1]]$fill), w$abridged$fill)
  expect_equal(hollow[[1]]$colour, w$abridged$rim)
  outline <- built$plot$scales$get_scales("colour")
  expect_equal(as.vector(outline$get_breaks()), "abridged")
  expect_equal(outline$get_labels(), "length only: sequence not read")
  expect_equal(w$abridged$label, "length only: sequence not read")
  expect_false(w$abridged$label %in% levels(w$runs$kind))
  inside <- Filter(function(d) "label" %in% names(d), boxed)
  expect_length(inside, 1)
  expect_equal(inside[[1]]$label, "75 kb \u00b7 length only")
  expect_equal(c(inside[[1]]$xmin, inside[[1]]$xmax), c(20000, 95000))
})

test_that("a stretch with its length only has a solid rim heavier than a gap's hairline, over a pale fill where a gap is white", {
  key <- rows_key("R", c(away = "a", outside = "o", missing = "m", departure = "d", own = "w", mixed = "x", unread = "u"),
    list(label = "length only: sequence not read", count = "2 of 4 haplotypes", fill = "#f4f4f4", rim = "#808080"),
    walk_hued = FALSE, off_text = "off R's path"
  )
  gaps <- c("a", "o", "m", "d", "w", "x", "u")
  expect_equal(key$dash[["abridged"]], "solid")
  expect_gt(key$linewidth[["abridged"]], 2 * max(key$linewidth[gaps]))
  expect_setequal(key$fill[gaps], "white")
  expect_false(key$fill[["abridged"]] == "white")
  expect_equal(key$text[["abridged"]], "length only: sequence not read\n2 of 4 haplotypes")
  expect_equal(key$text[[key$off]], "off R's path")
})

test_that("the words inside a box are whole where they fit, shrunk to fit down to 5.5 pt, then the short form, then nothing", {
  fit <- function(room, high) fit_box_text("70 kb \u00b7 length only", "70 kb", wide = 80, short_wide = 20, room, high, size = 7)
  expect_equal(fit(100, 10), data.frame(text = "70 kb \u00b7 length only", size = 7))
  expect_equal(fit(100, 6), data.frame(text = "70 kb \u00b7 length only", size = 6))
  expect_equal(fit(72, 10), data.frame(text = "70 kb \u00b7 length only", size = 6.3))
  expect_equal(fit(80 * 5.5 / 7, 5.5), data.frame(text = "70 kb \u00b7 length only", size = 5.5))
  expect_equal(fit(60, 10), data.frame(text = "70 kb", size = 7))
  expect_equal(fit(18, 10), data.frame(text = "70 kb", size = 6.3))
  expect_true(is.na(fit(15, 10)$text))
  expect_true(is.na(fit(100, 5.4)$text))
  expect_equal(fit(c(100, 60, 15), 10)$text, c("70 kb \u00b7 length only", "70 kb", NA))
})

test_that("a box's words are drawn in the box at the size that fits it, a box too small for its short form empty", {
  boxes <- data.frame(
    xmin = c(0.1, 0.5), xmax = c(0.102, 0.9), ymin = 0.4, ymax = 0.6,
    label = "70 kb \u00b7 length only", short = "70 kb", colour = "grey20", size = 2.5
  )
  grDevices::pdf(NULL, width = 6, height = 2)
  on.exit(grDevices::dev.off())
  text <- function(boxes) grid::makeContent(grid::gTree(boxes = boxes, pad = 3, cl = "bandage_box_text"))$children[[1]]
  full <- 2.5 * ggplot2::.pt
  whole <- text(boxes)
  expect_equal(whole$label, "70 kb \u00b7 length only")
  expect_equal(as.numeric(whole$x), 0.7)
  expect_equal(whole$gp$fontsize, full)
  shrunk <- text(transform(boxes, ymin = 0.5 - 3 / 144, ymax = 0.5 + 3 / 144))
  expect_equal(shrunk$label, "70 kb \u00b7 length only")
  expect_equal(shrunk$gp$fontsize, 6, tolerance = 0.01)
  narrow <- text(transform(boxes, xmax = c(0.102, 0.57)))
  expect_equal(narrow$label, "70 kb")
  expect_equal(narrow$gp$fontsize, full)
  dropped <- transform(boxes, ymin = 0.49, ymax = 0.51)
  expect_length(grid::makeContent(grid::gTree(boxes = dropped, pad = 3, cl = "bandage_box_text"))$children, 0)
  expect_equal(text(boxes[setdiff(names(boxes), "short")])$label, "70 kb \u00b7 length only")
})

test_that("a placeholder's length is labelled as the Bandage view labels it, and with labels.lengths every node's but the reference's", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(unloaded_gfa, gfa)
  g <- bandage_layout(gfa, layout = "anchored", data = list(reference = "R"), labels = list(lengths = list(show = FALSE)))
  expect_equal(g$labels$kind, "placeholder")
  expect_equal(g$labels$text, "75 kb")
  p <- ggplot2::autoplot(g)
  drawn <- ggplot2::layer_data(p, length(p$layers) - 5)
  expect_equal(drawn$label, "75 kb")
  expect_true("length only: sequence not read" %in% g$graph_key$text)
  every <- bandage_layout(gfa, layout = "anchored", data = list(reference = "R"), labels = list(lengths = list(show = TRUE)))
  expect_equal(every$labels$kind[1], "placeholder")
  expect_setequal(every$labels$text, "75 kb")
})

# Three haplotypes leave the reference at one point for 300, 500 and 700 bp
# the cut did not load, which the anchored layout lays on one spot
one_spot_gfa <- c(
  paste0("S\tr1\t", strrep("A", 2000)),
  paste0("S\tr2\t", strrep("C", 2000)),
  "L\tr1\t+\tr2\t+\t0M",
  "W\tref\t0\tchr\t0\t4000\t>r1>r2",
  unlist(Map(function(i, bp) {
    c(
      sprintf("S\tp%d\t*\tLN:i:%d\tnl:i:1", i, bp),
      sprintf("L\tr1\t+\tp%d\t+\t0M", i),
      sprintf("L\tp%d\t+\tr2\t+\t0M", i),
      sprintf("W\th%d\t1\tchr\t0\t%d\t>r1>p%d>r2", i, 4000 + bp, i)
    )
  }, 0:2, c(300, 500, 700)))
)

# The box bandage-core keeps clear for a label, in its px: a node's length in
# 10 px text on a 13 px line (graphLabels.ts), a gene's name in 11 px text
# with 4 px round it (overlayLabels.ts)
core_box <- function(kind, text) {
  length <- kind %in% c("length", "placeholder")
  data.frame(
    w = ifelse(length, nchar(text) * 5.7 + 6, nchar(text) * 6.2 + 8),
    h = ifelse(length, 13, 11 + 2 * 4)
  )
}

# The plot drawn with its panel `width` px wide and room for it below, its
# panel's px for each of the layout's px, and each label it draws as the px
# its backing takes
drawn_labels <- function(p, g) {
  panel_px <- function(device_width) {
    grDevices::pdf(NULL, width = device_width, height = 2 * device_width)
    on.exit(grDevices::dev.off())
    grid::grid.draw(ggplot2::ggplotGrob(p))
    grid::grid.force()
    vps <- grid::grid.ls(viewports = TRUE, grobs = FALSE, print = FALSE)$name
    grid::seekViewport(grep("^panel[.-]", vps, value = TRUE)[1])
    width_px(grid::unit(1, "npc"))
  }
  around <- 8 - panel_px(8) / 96
  device_width <- g$meta$width / 96 + around
  grDevices::pdf(NULL, width = device_width, height = 2 * device_width)
  on.exit(grDevices::dev.off())
  built <- ggplot2::ggplot_build(p)
  gt <- ggplot2::ggplot_gtable(built)
  backed <- list()
  find <- function(x) {
    if (inherits(x$children$box, "roundrect")) {
      backed[[length(backed) + 1]] <<- data.frame(
        text = x$children[[2]]$children[[1]]$label,
        w = width_px(x$children$box$width),
        h = grid::convertHeight(x$children$box$height, "inches", valueOnly = TRUE) * 96
      )
    }
    for (child in x$children) find(child)
  }
  find(gt$grobs[[which(startsWith(gt$layout$name, "panel"))[1]]])
  x_range <- built$layout$panel_params[[1]]$x.range
  list(
    scale = panel_px(device_width) / diff(x_range) / g$meta$scaleX,
    labels = do.call(rbind, backed)
  )
}

test_that("laid out at the size its panel is drawn at, each length and gene name is drawn the size bandage-core left room for", {
  g <- bandage_layout(
    rgfa, genes = test_path("testdata", "ecoli_genes.bed"), labels = list(lengths = list(show = TRUE)),
    width = 600, height = 400
  )
  drawn <- drawn_labels(autoplot(g), g)
  expect_equal(drawn$scale, 1, tolerance = 0.01)
  placed <- g$labels[g$labels$kind %in% c("length", "gene"), ]
  expect_setequal(placed$kind, c("length", "gene"))
  backing <- drawn$labels[match(placed$text, drawn$labels$text), ]
  room <- core_box(placed$kind, placed$text) * drawn$scale
  expect_true(all(backing$w <= room$w * 1.1 & backing$w >= room$w * 0.7))
  expect_true(all(backing$h <= room$h))
})

test_that("placeholders on one spot, too short to hold any of their lengths, are counted under the key's length only row", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(one_spot_gfa, gfa)
  g <- bandage_layout(gfa, layout = "anchored", labels = list(lengths = list(show = FALSE)))
  expect_false("placeholder" %in% g$labels$kind)
  note <- "3 unlabelled, 700 bp or less each"
  expect_equal(g$graph_key$under[g$graph_key$text == "length only: sequence not read"], note)
  expect_true(note %in% drawn_keys(ggplot2::autoplot(g), 8)$labels)
})

test_that("a gene lands on the backbone nodes under it", {
  g <- bandage_layout(rgfa, genes = test_path("testdata", "ecoli_genes.bed"))
  expect_equal(g$genes$gene, "geneA")
  expect_gt(nrow(g$exons), 0)
  expect_true(all(g$exons$node %in% g$nodes$node))
  g$exons <- g$exons[0, ]
  expect_no_error(ggplot2::ggplot_build(autoplot(g)))
})

test_that("the exon outline takes bandage-core's exon gold, and the gene's name its place and leader on a backing with no frame", {
  g <- bandage_layout(rgfa, genes = test_path("testdata", "ecoli_genes.bed"))
  guides <- function(p) names(p$guides$guides)
  expect_true("bandage_genes" %in% guides(ggplot2::ggplot(g) + geom_bandage_genes()))
  expect_false("bandage_genes" %in% guides(ggplot2::ggplot(g) + geom_bandage_genes(key = NULL)))
  p <- ggplot2::ggplot(g) + geom_bandage_genes(key = NULL)
  outline <- ggplot2::layer_data(p, 1)
  leader <- ggplot2::layer_data(p, 2)
  name <- ggplot2::layer_data(p, 3)
  expect_equal(unique(outline$colour), g$meta$inks$exon)
  expect_equal(g$meta$inks$exon, core_exon())
  gene <- g$labels[g$labels$kind == "gene", ]
  expect_equal(name$label, gene$text)
  expect_equal(c(name$x, name$y), c(gene$x, gene$y))
  expect_equal(nrow(leader), sum(!is.na(gene$x1)))
  expect_true(is.na(p$layers[[3]]$geom_params$border.colour))
  # a BED line with no blocks is one exon, the whole gene
  expect_equal(g$graph_key$text[g$graph_key$section == "exon"], "gene")
  expect_equal(g$graph_key$color[g$graph_key$section == "exon"], g$meta$inks$exon)
})

test_that("the key drops the exon outline once the layout's exons are dropped", {
  g <- bandage_layout(rgfa, genes = test_path("testdata", "ecoli_genes.bed"))
  outlined <- sum(key_rows(g)$swatch == "outline")
  expect_gt(outlined, 0)
  g$exons <- g$exons[0, ]
  expect_equal(sum(key_rows(g)$swatch == "outline"), outlined - 1)
})

test_that("each gene is named as bandage-core names it: a pin with no label, as an accession beside a symbol, is outlined and not named", {
  bed <- tempfile(fileext = ".bed")
  on.exit(unlink(bed))
  writeLines(c("chr\t1004520\t1004560\tgeneB\t0\t+", "chr\t1004600\t1004650\tLOC105378878\t0\t+"), bed)
  g <- bandage_layout(pggb, genes = bed)
  expect_equal(g$genes$gene, c("geneB", "LOC105378878"))
  expect_equal(g$genes$label, c("geneB", NA))
  expect_true("LOC105378878" %in% g$exons$gene)
  named <- ggplot2::layer_data(ggplot2::ggplot(g) + geom_bandage_genes(key = NULL), 3)
  expect_equal(named$label, "geneB")
  expect_equal(c(named$x, named$y), unlist(g$labels[g$labels$kind == "gene", c("x", "y")], use.names = FALSE))
})

test_that("a gene dropped from the layout's genes goes unnamed", {
  g <- bandage_layout(rgfa, genes = test_path("testdata", "ecoli_genes.bed"))
  names_drawn <- function(g) nrow(ggplot2::layer_data(ggplot2::ggplot(g) + geom_bandage_genes(key = NULL), 3))
  expect_equal(names_drawn(g), 1)
  g$genes <- g$genes[g$genes$gene != "geneA", ]
  expect_equal(names_drawn(g), 0)
  expect_no_error(ggplot2::ggplot_build(autoplot(g)))
})

test_that("a gene file naming the backbone otherwise warns, and the genes' contigs bind it", {
  bed <- tempfile(fileext = ".bed")
  on.exit(unlink(bed))
  writeLines("NC_000913.3\t994000\t998000\tgeneA\t0\t+", bed)
  expect_warning(
    g <- bandage_layout(rgfa, genes = bed),
    'names chr; it has NC_000913.3. Give the genes. data contigs .* c\\("chr" = "<name>"\\)'
  )
  expect_equal(nrow(g$genes), 0)
  g <- expect_no_warning(
    bandage_layout(rgfa, genes = list(data = list(url = bed, contigs = c(chr = "NC_000913.3"))))
  )
  expect_equal(g$genes$gene, "geneA")
  expect_equal(g$spec$genes$data$contigs, list(chr = "NC_000913.3"))
})

test_that("the contig warning pairs each contig with the file's name for the same chromosome, and with a placeholder where it finds none", {
  ncbi <- c("NC_000001.11", "NC_000006.12", "NC_000023.11", "NC_000024.10", "NC_012920.1", "NT_187361.1")
  said <- function(contigs, names) unbound_genes("genes.gff.gz", list(contigs = contigs, names = names))
  expect_equal(
    said("chr6", ncbi),
    paste0(
      "no sequence in genes.gff.gz names chr6; it has NC_000001.11, NC_000006.12, NC_000023.11, NC_000024.10, .... ",
      "Give the genes' data contigs the file's name for each, as ",
      'list(data = list(url = , contigs = c("chr6" = "NC_000006.12")))'
    )
  )
  expect_match(said(c("chrX", "chrY", "chrM"), ncbi), 'c("chrX" = "NC_000023.11", "chrY" = "NC_000024.10", "chrM" = "NC_012920.1")', fixed = TRUE)
  expect_match(said(c("chr6", "chr7"), ncbi), 'contigs = c("chr6" = "NC_000006.12")))', fixed = TRUE)
  expect_match(said("chr6", c("Chromosome_6", "scaffold_1")), '"chr6" = "Chromosome_6"', fixed = TRUE)
  none <- said("chr", "NC_000913.3")
  expect_match(none, 'names chr; it has NC_000913.3. Give .* contigs = c\\("chr" = "<name>"\\)\\)\\), with a name from the file in place of each <name>$')
  expect_false(grepl('"chr" = "NC_000913.3"', none, fixed = TRUE))
  expect_match(said("chr6", c("NC_000006.11", "NC_000006.12")), '"chr6" = "<name>"', fixed = TRUE)
  expect_match(said("chr6", character()), '^no sequence in genes.gff.gz names chr6\\. Give .*"chr6" = "<name>"')
})

test_that("a GFF3 with NCBI's accessions warns with the accession of the graph's chromosome, which then binds", {
  gff <- tempfile(fileext = ".gff3")
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(c(gff, gfa)))
  writeLines(
    c(
      "##gff-version 3",
      "NC_000001.11\tBestRefSeq\tgene\t11874\t14409\t.\t+\t.\tID=gene-DDX11L1;Name=DDX11L1",
      "NC_000006.12\tBestRefSeq\tgene\t21\t60\t.\t+\t.\tID=gene-C4A;Name=C4A",
      "NC_000006.12\tBestRefSeq\texon\t21\t40\t.\t+\t.\tID=exon-1;Parent=gene-C4A"
    ),
    gff
  )
  writeLines(
    c(
      "S\ta\t*\tLN:i:50", "S\tb\t*\tLN:i:50", "S\tc\t*\tLN:i:20", "L\ta\t+\tb\t+\t0M", "L\ta\t+\tc\t+\t0M", "L\tc\t+\tb\t+\t0M",
      "W\tGRCh38\t0\tchr6\t0\t100\t>a>b", "W\tS\t1\tctg\t0\t120\t>a>c>b"
    ),
    gfa
  )
  expect_warning(
    g <- bandage_layout(gfa, genes = gff),
    'names chr6; it has NC_000001.11, NC_000006.12. Give the genes\' data contigs the file\'s name for each, as list(data = list(url = , contigs = c("chr6" = "NC_000006.12")))',
    fixed = TRUE
  )
  expect_equal(nrow(g$genes), 0)
  bound <- expect_no_warning(bandage_layout(gfa, genes = list(data = list(url = gff, contigs = c(chr6 = "NC_000006.12")))))
  expect_equal(bound$genes$gene, "C4A")
})

test_that("the genes' names keep only those genes, and genes.show = FALSE pins none", {
  bed <- tempfile(fileext = ".bed")
  on.exit(unlink(bed))
  writeLines(c("chr\t1004520\t1004560\tgeneB\t0\t+", "chr\t1004600\t1004650\tgeneC\t0\t+"), bed)
  expect_equal(bandage_layout(pggb, genes = list(data = list(url = bed, names = "geneC")))$genes$gene, "geneC")
  expect_equal(nrow(bandage_layout(pggb, genes = list(show = FALSE, data = list(url = bed)))$genes), 0)
})

test_that("a GTF file's genes are read as a GFF3 file's are, grouped by gene_id and named by gene_name", {
  gtf <- tempfile(fileext = ".gtf")
  on.exit(unlink(gtf))
  writeLines(
    c(
      'chr\tt\tgene\t1004521\t1004560\t.\t+\t.\tgene_id "g1"; gene_name "geneB";',
      'chr\tt\texon\t1004521\t1004540\t.\t+\t.\tgene_id "g1"; gene_name "geneB"; transcript_id "t1";'
    ),
    gtf
  )
  g <- bandage_layout(pggb, genes = gtf)
  expect_equal(g$genes$gene, "geneB")
  expect_equal(g$spec$genes$data$format$type, "gtf")
  expect_equal(g$meta$spec$genes$data$format$type, "gtf")
  expect_equal(g$graph_key$text[g$graph_key$section == "exon"], "exon")
  expect_equal(gene_format("https://example.org/genes.GTF.gz?token=1"), "gtf")
  expect_equal(gene_format("genes.bed.gz"), "bed")
  expect_equal(gene_format("genes.gff.gz"), "gff3")
  unnamed <- tempfile(fileext = ".txt")
  on.exit(unlink(unnamed), add = TRUE)
  file.copy(gtf, unnamed)
  stated <- bandage_layout(pggb, genes = list(data = list(url = unnamed, format = list(type = "gtf"))))
  expect_equal(stated$genes$gene, "geneB")
  expect_equal(stated$spec$genes$data$format$type, "gtf")
})

test_that("walk rows box the reference's genes on its row alone, name those the graph names, and key them", {
  bed <- tempfile(fileext = ".bed")
  on.exit(unlink(bed))
  writeLines(c("chr\t1004520\t1004560\tgeneB\t0\t+", "chr\t1004600\t1004650\tLOC105378878\t0\t+"), bed)
  expect_equal(NROW(bandage_walk_rows(pggb)$genes), 0)
  w <- bandage_walk_rows(pggb, genes = bed)
  expect_equal(w$genes$gene, c("geneB", "LOC105378878"))
  expect_equal(w$genes$label, c("geneB", NA))
  expect_setequal(w$genes$row, 0)
  expect_equal(w$genes$xmax - w$genes$xmin, c(40, 50))
  reference <- w$runs[w$runs$row == 0, ]
  at <- reference$xmin[1] + 1004520 - reference$referenceStart[1]
  expect_equal(w$genes$xmin[1], at)
  built <- ggplot2::ggplot_build(autoplot(w))
  written <- vapply(built$plot$layers, function(l) inherits(l$geom, "GeomBandageGeneNames"), NA)
  expect_equal(built$data[[which(written)]]$label, "geneB")
  outline <- built$plot$scales$get_scales("colour")
  expect_equal(outline$get_labels()[as.vector(outline$get_breaks()) == "gene"], "gene on K12")
  plain <- ggplot2::ggplot_build(autoplot(bandage_walk_rows(pggb)))$plot$scales$get_scales("colour")
  expect_false("gene" %in% as.vector(plain$get_breaks()))
})

test_that("a gene's name with no room over its box takes a higher lane, or is counted", {
  expect_equal(gene_name_lanes(c(50, 200), c(40, 40), 1), c(0, 0))
  # 80 is under the first name, so no line could reach a name over it
  expect_equal(gene_name_lanes(c(50, 80), c(80, 80), 3), c(0, NA))
  expect_equal(gene_name_lanes(c(50, 100), c(80, 80), 3), c(0, 1))
  expect_equal(gene_name_lanes(c(50, 100), c(80, 80), 1), c(0, NA))
  # 100's line passes lane 0, so a name there may not cover it
  expect_equal(gene_name_lanes(c(50, 100, 130), c(80, 80, 80), 2), c(0, 1, NA))
  expect_equal(gene_name_lanes(c(50, 300), c(40, 40), 1, taken = c(290, Inf)), c(0, NA))
})

test_that("walk rows name each gene or say how many they leave unnamed", {
  bed <- tempfile(fileext = ".bed")
  on.exit(unlink(bed))
  starts <- seq(1004500, 1004900, by = 10)
  writeLines(sprintf("chr\t%d\t%d\tgene%02d\t0\t+", starts, starts + 8, seq_along(starts)), bed)
  drawn <- function(w, ...) {
    p <- autoplot(w)
    at <- which(vapply(p$layers, function(l) inherits(l$geom, "GeomBandageGeneNames"), NA))
    grDevices::pdf(NULL, ...)
    on.exit(grDevices::dev.off())
    grid::pushViewport(grid::viewport())
    tree <- grid::makeContent(ggplot2::layer_grob(p, at)[[1]])
    unlist(lapply(tree$children, function(g) g$label))
  }
  w <- bandage_walk_rows(pggb, genes = bed)
  written <- drawn(w, width = 6, height = 4)
  names <- grep("^gene", written, value = TRUE)
  left <- setdiff(written, names)
  expect_gt(length(names), 5)
  expect_equal(left, unnamed_genes(NROW(w$genes) - length(names)))
  few <- bandage_walk_rows(pggb, genes = list(data = list(url = bed, names = c("gene01", "gene20"))))
  expect_equal(gene_name_room(few$genes, max(few$rows$xmax)), 0.8)
  expect_gt(gene_name_room(w$genes, max(w$rows$xmax)), 0.8)
  expect_setequal(drawn(few, width = 6, height = 4), c("gene01", "gene20"))
})

test_that("walk rows take the genes' names, show and contigs as a layout does, and warn of a file that names the reference otherwise", {
  bed <- tempfile(fileext = ".bed")
  on.exit(unlink(bed))
  writeLines(c("chr\t1004520\t1004560\tgeneB\t0\t+", "chr\t1004600\t1004650\tgeneC\t0\t+"), bed)
  expect_equal(bandage_walk_rows(pggb, genes = list(data = list(url = bed, names = "geneC")))$genes$gene, "geneC")
  expect_equal(NROW(bandage_walk_rows(pggb, genes = list(show = FALSE, data = list(url = bed)))$genes), 0)
  writeLines("NC_000913.3\t1004520\t1004560\tgeneB\t0\t+", bed)
  expect_warning(w <- bandage_walk_rows(pggb, genes = bed), 'names chr; it has NC_000913.3')
  expect_equal(NROW(w$genes), 0)
  bound <- expect_no_warning(
    bandage_walk_rows(pggb, genes = list(data = list(url = bed, contigs = c(chr = "NC_000913.3"))))
  )
  expect_equal(bound$genes$gene, "geneB")
})

test_that("walk rows measure each walk on its own bp", {
  w <- bandage_walk_rows(pggb)
  expect_s3_class(w, "bandage_walk_rows")
  expect_equal(w$rows$label[1], "K12")
  bars <- tapply(w$runs$bp, w$runs$row, sum)
  expect_equal(as.vector(bars), w$rows$bp)
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(w)))
})

test_that("haplotypes picks a GFA's rows by sample or sample#haplotype", {
  w <- bandage_walk_rows(pggb, haplotypes = c("IAI39", "Sakai#1"))
  expect_setequal(w$rows$label, c("K12", "IAI39", "Sakai"))
  expect_equal(w$rows$label[1], "K12")
  expect_true(all(w$links$row < 2))
})

test_that("haplotypes picks a walk named without its range, as walks does, and warns on one matching none", {
  expect_warning(
    w <- bandage_walk_rows(pggb, haplotypes = c("IAI39#1#chr", "nope")),
    "no walk named nope; the graph has K12#1#chr"
  )
  expect_equal(w$rows$label, c("K12", "IAI39"))
})

test_that("ribbons join neighbouring rows inside both bars", {
  w <- bandage_walk_rows(pggb)
  l <- w$links
  expect_gt(nrow(l), 0)
  expect_true(all(l$a0 >= 0 & l$a1 <= w$rows$bp[l$row + 1]))
  expect_true(all(pmin(l$b0, l$b1) >= 0))
  expect_true(all(pmax(l$b0, l$b1) <= w$rows$bp[l$row + 2] + 1e-6))
  expect_equal(w$rows$bp[-1], sort(w$rows$bp[-1], decreasing = TRUE))
  shared <- bandage_walk_rows(pggb, sort = "shared")
  expect_setequal(shared$rows$label, w$rows$label)
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(shared, ribbons = FALSE)))
})

test_that("a walk measured from one flank says it gets no ribbons", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(c(
    "H\tVN:Z:1.1",
    paste0("S\t", 1:6, "\t", strrep("A", 10)),
    "L\t1\t+\t2\t+\t0M", "L\t2\t+\t3\t+\t0M", "L\t3\t+\t4\t+\t0M", "L\t4\t+\t5\t+\t0M",
    "L\t2\t+\t6\t+\t0M", "L\t6\t+\t4\t+\t0M",
    "W\tref\t0\tchr\t0\t50\t>1>2>3>4>5",
    "W\thap\t1\tc1\t0\t50\t>1>2>6>4>5",
    "W\tcut\t1\tc2\t0\t25\t>1>2>6"
  ), gfa)
  w <- bandage_walk_rows(gfa, region = "ref#0#chr:21-30")
  partial <- w$rows[w$rows$label == "cut#1", ]
  expect_false(partial$linked)
  expect_match(partial$readout, "no ribbons$")
  expect_match(partial$line, "no ribbons$")
  expect_false(any(grepl("no ribbons", w$rows$readout[w$rows$linked])))
  expect_false(any(grepl("the cut", w$rows$readout)))
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(w)))
})

test_that("walk rows with no ribbons or blocks keep their tables' columns", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(c(
    "H\tVN:Z:1.1",
    paste0("S\t", 1:6, "\t", strrep("A", 10)),
    "L\t1\t+\t2\t+\t0M", "L\t2\t+\t3\t+\t0M", "L\t3\t+\t4\t+\t0M", "L\t4\t+\t5\t+\t0M",
    "L\t2\t+\t6\t+\t0M",
    "W\tref\t0\tchr\t0\t50\t>1>2>3>4>5",
    "W\tcut\t1\tc2\t0\t25\t>1>2>6"
  ), gfa)
  w <- bandage_walk_rows(gfa, region = "ref#0#chr:21-30")
  expect_equal(nrow(w$links), 0)
  expect_named(w$links, c("row", "a0", "a1", "b0", "b1"))
  expect_equal(nrow(w$blocks), 0)
  expect_true(all(c("row", "start", "bp", "block", "letter") %in% names(w$blocks)))
  expect_no_error(ggplot2::ggplot_gtable(ggplot2::ggplot_build(ggplot2::autoplot(w))))
})

test_that("a reference filed in pieces out of order flanks its rows as the core does", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(c(
    paste0("S\t", 1:4, "\t", strrep("A", 10)),
    "L\t1\t+\t2\t+\t0M", "L\t2\t+\t3\t+\t0M", "L\t3\t+\t1\t+\t0M", "L\t1\t+\t4\t+\t0M",
    "W\tref\t0\tchr\t20\t50\t>3>1>4",
    "W\tref\t0\tchr\t0\t20\t>1>2",
    "W\thap\t1\tc\t0\t50\t>1>2>3>1>4"
  ), gfa)
  w <- bandage_walk_rows(gfa, region = "ref#0#chr:21-30")
  expect_true(all(w$rows$linked))
  expect_gt(nrow(w$links), 0)
})

test_that("a node the graph does not declare leaves the other blocks lettered", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  writeLines(c(
    paste0("S\t", 1:5, "\t", strrep("A", 10)),
    "L\t1\t+\t2\t+\t0M", "L\t2\t+\t3\t+\t0M", "L\t2\t+\t4\t+\t0M", "L\t4\t+\t3\t+\t0M",
    "L\t3\t+\t5\t+\t0M",
    "W\tref\t0\tchr\t0\t40\t>1>2>3>5",
    "W\ta\t1\tc\t0\t50\t>1>2>4>3>5",
    "W\tb\t1\tc\t0\t50\t>1>2>4>3>5",
    "W\tc\t1\tc\t0\t60\t>1>2>4>9>3>5"
  ), gfa)
  w <- bandage_walk_rows(gfa)
  expect_setequal(w$rows$label[w$blocks$row + 1], c("a#1", "b#1", "c#1"))
  expect_equal(unique(w$blocks$letter), "A")
})

test_that("a block too narrow to draw gets no letter", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  block <- function(n) {
    writeLines(c(
      paste0("S\t", 1:4, "\t", strrep(c("A", "A", "A", "C"), c(1000, 10, 1000, n))),
      "L\t1\t+\t2\t+\t0M", "L\t2\t+\t3\t+\t0M", "L\t1\t+\t4\t+\t0M", "L\t4\t+\t3\t+\t0M",
      "P\tref#0#chr\t1+,2+,3+\t*",
      "P\ta#1#c\t1+,4+,3+\t*",
      "P\tb#1#c\t1+,4+,3+\t*"
    ), gfa)
    bandage_walk_rows(gfa)$blocks
  }
  expect_equal(nrow(block(10)), 0)
  expect_equal(unique(block(200)$letter), "A")
})

# GRCh38's C4A and C4B as syng folds them: the reference walks 2 and 3 twice
collapsed_repeat <- function() {
  gfa <- tempfile(fileext = ".gfa")
  writeLines(c(
    paste0("S\t", 1:4, "\t", strrep("A", c(100, 10, 20, 100))),
    "L\t1\t+\t2\t+\t0M", "L\t2\t+\t3\t+\t0M", "L\t3\t+\t2\t+\t0M", "L\t3\t+\t4\t+\t0M",
    "P\tref#0#chr\t1+,2+,3+,2+,3+,4+\t*",
    "P\ta#1#c\t1+,2+,3+,2+,3+,2+,3+,4+\t*"
  ), gfa)
  gfa
}

test_that("a reference walking a collapsed repeat twice keeps one smooth row", {
  gfa <- collapsed_repeat()
  on.exit(unlink(gfa))
  w <- bandage_walk_rows(gfa)
  on <- w$runs[w$runs$row == 0 & w$runs$onReference, ]
  expect_equal(nrow(on), 1)
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(w, hues = "rainbow")))
})

test_that("rows with nothing off the reference's path and no ribbons draw without a warning", {
  gfa <- collapsed_repeat()
  on.exit(unlink(gfa))
  w <- bandage_walk_rows(gfa)
  expect_no_warning(ggplot2::ggplot_build(ggplot2::autoplot(w, ribbons = FALSE, hues = "rainbow")))
})

test_that("a layout coloured by position keys its ramp by the reference's name and span, and no ramp while walks are lifted", {
  p <- ggplot2::autoplot(bandage_layout(pggb))
  k <- drawn_keys(p, 8)$labels
  expect_match(k[1], "^position on ")
  expect_match(k[2], "^[0-9,]+-[0-9,]+ \\(")
  expect_null(p$labels$caption)
  lifted <- bandage_layout(pggb, walks = lifted)
  expect_false("ramp" %in% lifted$graph_key$section)
})

test_that("a key entry draws the motif core gives it, whatever its kind, and a kind with no mark is an error", {
  g <- bandage_layout(pggb, width = 4000, sites = list(small = list(show = TRUE)))
  key <- key_rows(g)
  draw <- function(k) swatch_grob(k, 0, grid::unit(0.5, "npc"))
  marked <- key[nzchar(key$swatch), ]
  for (i in seq_len(nrow(marked))) expect_s3_class(draw(marked[i, ]), "grob")
  skip <- key[key$swatch == "skip", ][1, ]
  skip$swatch <- "a kind core adds"
  expect_s3_class(draw(skip), "gTree")
  expect_error(draw(key_entry(swatch = "a kind core adds")), "no mark for a `a kind core adds` entry")
})

test_that("the key's skip rows are bandage-core's, a graph with walks keying its skips by an arch of round dots", {
  g <- bandage_layout(pggb, width = 4000, sites = list(small = list(show = TRUE)))
  skips <- g$graph_key[g$graph_key$section == "skips", ]
  expect_gt(nrow(skips), 0)
  marks <- g$graph_key_marks[g$graph_key_marks$key %in% skips$key, ]
  expect_true(any(marks$shape == "curve"))
  expect_equal(unique(marks$dash), "0 5")
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  grobs <- key_grobs(key_rows(g), TRUE, 2000)$grobs
  parts <- unlist(lapply(grobs, function(x) if (inherits(x, "gTree")) x$children else list(x)), recursive = FALSE)
  arches <- Filter(function(x) inherits(x, "bandage_dots"), parts)
  expect_length(arches, nrow(skips))
  dots <- grid::makeContent(arches[[1]])$children[[1]]
  expect_equal(grid::convertX(dots$r, "inches", valueOnly = TRUE) * 96, rep(1, length(dots$x)))
})

test_that("a skip is a line of round dots, one on each foot, and a link and a lifted walk's lane are unbroken", {
  g <- bandage_layout(pggb, walks = lifted, sites = list(small = list(show = TRUE)))
  expect_true(all(g$edges$deletion[g$edges$dotted]))
  expect_true(any(g$edges$dotted))
  expect_false(any(g$edges$dotted[g$edges$mark == "lane"]))
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = px(100), height = px(50)))
  x <- grid::unit(c(0, 0.5, 1), "npc")
  line <- dots_grob(x, grid::unit(c(0, 0, 0), "npc"), c(1, 1, 1), 2, "#777777", gap = 3)
  dots <- grid::makeContent(line)$children[[1]]
  expect_equal(grid::convertX(dots$x, "inches", valueOnly = TRUE) * 96, seq(0, 100, 5))
  # a line too short for two dots and a gap has its two feet, and a point one dot
  expect_equal(dots_along(c(0, 1), c(0, 0), 5)$x, c(0, 1))
  expect_equal(dots_along(c(2, 2), c(0, 0), 5)$x, 2)
  layers <- ggplot2::ggplot_build(ggplot2::ggplot(g) + geom_bandage_edges())
  panel <- GeomBandageEdges$draw_panel(layers$data[[1]], layers$layout$panel_params[[1]], layers$layout$coord)
  kinds <- vapply(panel$children, function(child) inherits(child, "bandage_dots"), TRUE)
  expect_true(any(kinds))
  expect_true(any(!kinds))
})

test_that("autoplot draws plain links, then nodes, then the links that skip reference sequence, then arrowheads", {
  p <- ggplot2::autoplot(bandage_layout(
    pggb,
    width = 4000, sites = list(small = list(show = TRUE)),
    links = list(arrows = list(every = TRUE))
  ))
  drawn <- function(layer) {
    t <- layer$layer_data(p$data)
    if ("curve" %in% names(t)) {
      ifelse(t$deletion, "skip", "link")
    } else if ("stroke" %in% names(t)) {
      rep("node", nrow(t))
    } else if ("halfWidth" %in% names(t)) {
      rep("arrow", nrow(t))
    }
  }
  expect_equal(rle(unlist(lapply(unname(p$layers), drawn)))$values, c("link", "node", "skip", "arrow"))
})

test_that("the rainbow scale runs core's reference ramp, red to magenta at the view's saturation", {
  sc <- scale_colour_bandage_rainbow(limits = c(0, 1))
  expect_equal(toupper(sc$map(c(0, 1))), c("#D92626", "#D926D9"))
  expect_setequal(
    bandage_schemes(),
    c("rainbow", "wheel", "random", "rank", "depth", "length", "grey", "blue", "red", "purple", "green", "orange")
  )
  for (scheme in bandage_schemes()) {
    expect_true(exists(paste0("scale_colour_bandage_", scheme)), info = scheme)
    expect_true(exists(paste0("scale_fill_bandage_", scheme)), info = scheme)
  }
  expect_error(scale_colour_bandage("viridis"), "no scheme viridis")
  random <- scale_colour_bandage_random()
  expect_s3_class(random, "ScaleBandageDiscrete")
  expect_equal(random$map(c("a", "b", "a"))[1], random$map("a"))
})

test_that("autoplot maps the spec's node colour and width, and a link's where it has one, with aes() and core's scales, drawing what core drew", {
  g <- bandage_layout(pggb)
  spec <- g$meta$spec$nodes$encoding
  expect_equal(spec$color$field, "position")
  expect_equal(spec$strokeWidth$field, "depth")
  p <- ggplot2::autoplot(g)
  nodes <- Filter(function(l) inherits(l$geom, "GeomBandageNodes") && isTRUE(l$bandage_rows$encoded) && isTRUE(l$bandage_rows$lifted), p$layers)[[1]]
  expect_equal(rlang::as_label(nodes$mapping$colour), "position")
  expect_equal(rlang::as_label(nodes$mapping$linewidth), "depth")
  expect_s3_class(p$scales$get_scales("colour"), "ScaleBandageContinuous")
  expect_equal(p$scales$get_scales("colour")$core$scheme, "rainbow")
  b <- ggplot2::ggplot_build(p)
  at <- which(vapply(p$layers, function(l) identical(l, nodes), TRUE))
  drawn <- b$data[[at]]
  core <- geom_bandage_nodes(data = g, lifted = TRUE, encoded = TRUE)$data
  expect_gt(nrow(core), 0)
  expect_equal(toupper(drawn$colour), toupper(core$color))
  expect_equal(drawn$linewidth * ggplot2::.pt, core$width)
  mapped_links <- function(p) {
    Filter(function(l) inherits(l$geom, "GeomBandageEdges") && isTRUE(l$bandage_rows$encoded), p$layers)
  }
  # every link is one width unless the spec states a field for it
  expect_length(mapped_links(p), 0)
  links <- mapped_links(ggplot2::autoplot(bandage_layout(
    pggb,
    links = list(encoding = list(strokeWidth = list(field = "depth")))
  )))
  expect_gt(length(links), 0)
  expect_equal(rlang::as_label(links[[1]]$mapping$linewidth), "depth")
})

test_that("a reference node the position ramp paints in pieces takes each piece's position, as core paints it", {
  g <- bandage_layout(pggb)
  n <- g$nodes[g$nodes$mark == "node", ]
  pieced <- tapply(n$stroke, n$node, function(s) length(unique(s)))
  long <- names(pieced)[pieced > 1]
  expect_gt(length(long), 0)
  one <- n[n$node == long[1], ]
  expect_gt(length(unique(one$position)), 1)
  expect_equal(core_colours(g$meta$spec$nodes$encoding$color$scale, one$position), one$color)
})

test_that("under a lift the lanes keep core's colours through I() and the node colour is not mapped", {
  g <- bandage_layout(pggb, walks = lifted)
  p <- ggplot2::autoplot(g)
  expect_null(p$scales$get_scales("colour"))
  expect_s3_class(p$scales$get_scales("linewidth"), "ScaleBandageContinuous")
  expect_true(all(g$nodes$mark[!is.na(g$nodes$walk)] == "lane"))
})

test_that("where resolve.scale.color is shared, a lifted walk's lanes map their colour with aes(), drawing what core drew", {
  for (field in c("progress", "position")) {
    g <- bandage_layout(
      pggb,
      walks = list(list(name = "K12", encoding = list(color = list(field = field)))),
      resolve = list(scale = list(color = "shared"))
    )
    p <- ggplot2::autoplot(g)
    lanes <- which(vapply(p$layers, function(l) isTRUE(l$bandage_rows$lanes), TRUE))
    expect_gt(length(lanes), 0)
    expect_equal(rlang::as_label(p$layers[[lanes[1]]]$mapping$colour), field)
    b <- ggplot2::ggplot_build(p)
    drawn <- unlist(lapply(lanes, function(i) toupper(b$data[[i]]$colour)))
    core <- toupper(c(g$nodes$color[g$nodes$mark == "lane"], g$edges$color[g$edges$mark == "lane"]))
    expect_setequal(drawn, core)
    expect_null(bandage_spec(p)$nodes)
  }
  apart <- bandage_layout(pggb, walks = list(list(name = "K12", encoding = list(color = list(field = "progress")))))
  p <- ggplot2::autoplot(apart)
  expect_false(any(vapply(p$layers, function(l) isTRUE(l$bandage_rows$lanes), TRUE)))
  expect_null(p$scales$get_scales("colour"))
})

test_that("bandage_spec writes a lane colour mapped with aes() and its scale into walks[].encoding.color, and the spec round-trips", {
  shared <- list(scale = list(color = "shared"))
  walk <- list(name = "K12", encoding = list(color = list(field = "progress", scale = list(scheme = "green"))))
  g <- bandage_layout(pggb, walks = list(walk), resolve = shared)
  expect_equal(bandage_spec(ggplot2::autoplot(g))$walks, list(walk))
  blue <- bandage_spec(ggplot2::autoplot(g) + scale_colour_bandage_blue())
  expect_equal(
    blue$walks[[1]]$encoding$color,
    list(field = "progress", scale = list(type = "linear", scheme = "blue"))
  )
  by_position <- ggplot2::ggplot(g) +
    geom_bandage_nodes(ggplot2::aes(colour = position), lanes = TRUE) +
    scale_colour_bandage_rainbow()
  expect_equal(bandage_spec(by_position)$walks[[1]]$encoding$color$field, "position")
  again <- bandage_layout(pggb, walks = blue$walks, resolve = blue$resolve)
  expect_equal(bandage_spec(ggplot2::autoplot(again)), blue)
  p <- ggplot2::autoplot(again)
  b <- ggplot2::ggplot_build(p)
  lanes <- which(vapply(p$layers, function(l) isTRUE(l$bandage_rows$lanes) && inherits(l$geom, "GeomBandageNodes"), TRUE))
  drawn <- unlist(lapply(lanes, function(i) toupper(b$data[[i]]$colour)))
  expect_setequal(drawn, toupper(again$nodes$color[again$nodes$mark == "lane"]))
  apart <- bandage_layout(pggb, walks = list(walk))
  expect_equal(bandage_spec(ggplot2::autoplot(apart))$walks, list(walk))
  expect_equal(bandage_spec(ggplot2::ggplot(apart) + geom_bandage_nodes(lanes = TRUE))$walks, list(walk))
  expect_error(
    bandage_spec(ggplot2::ggplot(g) + geom_bandage_nodes(ggplot2::aes(colour = depth), lanes = TRUE)),
    "walks\\[0\\].encoding.color.field"
  )
})

test_that("a scale + replaces takes its key entry out of the graph's key, and its guide names it", {
  g <- bandage_layout(pggb)
  expect_true("ramp" %in% g$graph_key$section)
  keyed <- function(p) drawn_keys(p, 8)$labels
  expect_match(keyed(ggplot2::autoplot(g))[1], "^position on ")
  replaced <- ggplot2::autoplot(g) + ggplot2::scale_colour_viridis_c("where")
  expect_false(any(grepl("^position on ", keyed(replaced))))
  expect_true("Node thickness" %in% keyed(replaced))
  by_depth <- bandage_layout(pggb, nodes = list(encoding = list(color = list(field = "depth"))))
  expect_true("node-color" %in% by_depth$graph_key$section)
  expect_match(keyed(ggplot2::autoplot(by_depth))[1], "^nodes by depth")
  expect_false(any(grepl("^nodes by depth", keyed(ggplot2::autoplot(by_depth) + ggplot2::scale_colour_viridis_c("depth")))))
  expect_false(any(grepl("^nodes by depth", keyed(ggplot2::autoplot(by_depth) + scale_colour_bandage_depth(limits = c(0, 10))))))
  expect_match(keyed(ggplot2::autoplot(by_depth) + ggplot2::theme_minimal())[1], "^nodes by depth")
})

test_that("bandage_spec writes autoplot's plot back as the spec stated, and a plot's changes as the grammar spells them", {
  g <- bandage_layout(pggb, walks = lifted, facet = "walk", ncol = 1, sites = list(small = list(show = TRUE)))
  spec <- bandage_spec(ggplot2::autoplot(g))
  expect_equal(spec$walks, list(list(name = lifted[1]), list(name = lifted[2])))
  expect_equal(spec$facet, list(field = "walk", columns = 1L))
  expect_equal(spec$sites, list(small = list(show = TRUE)))
  expect_equal(spec$data$format$type, "gfa")
  expect_null(spec$nodes)
  wide <- bandage_spec(ggplot2::autoplot(g) + ggplot2::facet_wrap(ggplot2::vars(panel), ncol = 2))
  expect_equal(wide$facet$columns, 2L)
  plain <- bandage_layout(pggb)
  mapped <- ggplot2::ggplot(plain) +
    geom_bandage_nodes(ggplot2::aes(colour = depth, linewidth = frequency)) +
    scale_colour_bandage_depth(limits = c(0, 5), type = "sqrt") +
    scale_linewidth_bandage(range = c(1, 9))
  enc <- bandage_spec(mapped)$nodes$encoding
  expect_equal(enc$color, list(field = "depth", scale = list(type = "sqrt", scheme = "depth", domainMin = 0L, domainMax = 5L)))
  expect_equal(enc$strokeWidth, list(field = "frequency", scale = list(type = "linear", range = list(1L, 9L))))
  viridis <- bandage_spec(ggplot2::autoplot(plain) + ggplot2::scale_colour_viridis_c())$nodes$encoding$color
  expect_equal(viridis$field, "position")
  expect_length(viridis$scale$range, 9)
  json <- jsonlite::toJSON(bandage_spec(mapped), auto_unbox = TRUE)
  expect_match(json, '"range":\\[1,9\\]')
  expect_error(
    bandage_spec(ggplot2::ggplot(plain) + geom_bandage_nodes(ggplot2::aes(colour = depth > 2))),
    "an expression"
  )
  expect_error(bandage_spec(ggplot2::ggplot(plain) + geom_bandage_nodes(ggplot2::aes(colour = name))), "nodes.encoding.color.field")
  expect_error(bandage_spec(ggplot2::ggplot(mtcars)), "bandage_layout")
})

test_that("a node opacity of NA, the spec's null, fades nothing under a lift, and bandage_spec writes it back", {
  expect_lt(min(bandage_layout(pggb, walks = lifted[1])$nodes$fade), 1)
  g <- bandage_layout(pggb, walks = lifted[1], nodes = list(encoding = list(opacity = NA)))
  expect_true(all(g$nodes$fade == 1))
  spec <- bandage_spec(ggplot2::autoplot(g))
  expect_identical(spec$nodes$encoding$opacity, NA)
  expect_match(as.character(jsonlite::toJSON(spec, auto_unbox = TRUE)), '"opacity":null', fixed = TRUE)
  expect_true(all(do.call(bandage_layout, c(list(pggb), spec[c("walks", "nodes")]))$nodes$fade == 1))
})

test_that("a constant mapping draws and leaves the spec alone, and the .data pronoun names a field", {
  plain <- bandage_layout(pggb)
  for (constant in list(ggplot2::aes(alpha = 0.5), ggplot2::aes(colour = "red"))) {
    p <- ggplot2::ggplot(plain) + geom_bandage_nodes(constant)
    expect_s3_class(ggplot2::ggplot_build(p), "ggplot_built")
    expect_null(bandage_spec(p)$nodes)
  }
  for (pronoun in list(ggplot2::aes(colour = .data$depth), ggplot2::aes(colour = .data[["depth"]]))) {
    p <- ggplot2::ggplot(plain) + geom_bandage_nodes(pronoun)
    expect_equal(bandage_spec(p)$nodes$encoding$color, list(field = "depth"))
  }
})

test_that("autoplot gives a channel's scale a guide named by its field only where the graph's key does not name it", {
  guide_of <- function(p, aesthetic) {
    built <- ggplot2::ggplot_build(p)
    sc <- built$plot$scales$get_scales(aesthetic)
    list(guide = sc$guide, name = sc$name)
  }
  expect_equal(guide_of(ggplot2::autoplot(bandage_layout(pggb)), "colour")$guide, "none")
  by_depth <- bandage_layout(pggb, nodes = list(encoding = list(color = list(field = "depth"))))
  expect_equal(guide_of(ggplot2::autoplot(by_depth), "colour")$guide, "none")
  expect_equal(guide_of(ggplot2::autoplot(by_depth), "linewidth")$guide, "none")
  by_length <- bandage_layout(pggb, nodes = list(encoding = list(strokeWidth = list(field = "length"))))
  expect_match(by_length$graph_key$text[by_length$graph_key$section == "node-width"], "^length 1 bp to ")
  expect_equal(guide_of(ggplot2::autoplot(by_length), "linewidth")$guide, "none")
  by_length$graph_key <- by_length$graph_key[by_length$graph_key$section != "node-width", ]
  expect_equal(guide_of(ggplot2::autoplot(by_length), "linewidth"), list(guide = "legend", name = "length"))
  one_depth <- bandage_layout(pggb)
  one_depth$nodes$depth <- 1
  one_depth$edges$depth <- 1
  one_depth$graph_key <- one_depth$graph_key[one_depth$graph_key$section != "node-width", ]
  expect_equal(guide_of(ggplot2::autoplot(one_depth), "linewidth")$guide, "none")
  every_walk <- bandage_layout(pggb, walks = c(
    lifted, "Sakai#1#chr:1133973-1134433", "CFT073#1#chr:1048590-1048883", "NCTC86#1#chr:1189696-1190158"
  ))
  expect_true(all(c(every_walk$nodes$mark, every_walk$edges$mark) == "lane"))
  expect_gt(length(unique(every_walk$edges$depth)), 1)
  expect_equal(guide_of(ggplot2::autoplot(every_walk), "linewidth")$guide, "none")
})

test_that("a key the grammar lacks, such as a retired flat field, is refused", {
  expect_error(bandage_layout(pggb, nodeWidth = "uniform"), "nodeWidth is no key here")
  expect_error(bandage_layout(pggb, colorScheme = "depth"), "colorScheme is no key here")
  expect_error(bandage_layout(pggb, layout = list(mode = "force", bubbleSpread = "open")), "layout.bubbleSpread is no key here")
})

test_that("a block letter marks the same off-reference nodes in every row, whatever the order", {
  w <- bandage_walk_rows(pggb)
  b <- w$blocks
  expect_true(all(tapply(b$row, b$letter, function(r) length(unique(r))) >= 2))
  expect_true(all(b$xmin >= 0 & b$xmax <= w$rows$bp[b$row + 1]))
  key <- function(x) {
    k <- paste(x$rows$label[x$blocks$row + 1], x$blocks$start, x$blocks$letter)
    sort(k)
  }
  expect_equal(key(bandage_walk_rows(pggb, sort = "shared")), key(w))
})

test_that("a bar on the reference's path is coloured by the reference position it covers", {
  w <- bandage_walk_rows(pggb)
  on <- w$runs[w$runs$kind == "on the reference's path", ]
  expect_false(anyNA(on$referenceStart))
  tiles <- bar_tiles(w$runs, max(w$rows$bp) / 600)
  expect_equal(tapply(tiles$xmax, tiles$row, max), tapply(w$runs$xmax, w$runs$row, max))
  expect_false(anyNA(tiles$position[tiles$kind == "on the reference's path"]))

  backwards <- data.frame(
    row = 0, xmin = 0, xmax = 100, bp = 100, kind = factor("on the reference's path"),
    referenceStart = 1000, reversed = TRUE
  )
  expect_true(all(diff(bar_tiles(backwards, 10)$position) < 0))
})

test_that("walk steps cover each walk end to end, a row per pass", {
  s <- bandage_walk_steps(test_path("testdata", "records.GRCh38.gfa"))
  expect_equal(max(s$end[s$walk == "GRCh38#0#chr1:0-10000"]), 10000)
  expect_equal(max(s$end[s$walk == "HG002#1#chr1:0-2000"]), 2000)
  expect_equal(s$start[-1][s$step[-1] > 1], s$end[-nrow(s)][s$step[-1] > 1])

  gfa <- tempfile(fileext = ".gfa")
  writeLines(c("S\ta\t*\tLN:i:10", "S\tb\tACGTA", "P\tloop\ta+,b+,a+\t*"), gfa)
  loop <- bandage_walk_steps(gfa)
  expect_equal(loop$pass, c(0, 0, 1))
  expect_equal(loop$start, c(0, 10, 15))

  writeLines(c("S\ta\t*\tLN:i:10", "S\tb\tACGTA", "P\tturns\ta+,b-,a-\t*"), gfa)
  expect_equal(bandage_walk_steps(gfa)$strand, c("+", "-", "-"))

  writeLines(c("S\ta\t*", "S\tb\tACGT", "P\th:0-4\ta+,z+\t*", "P\th:4-8\tb+,a+\t*", "P\tq\t\t*"), gfa)
  pieces <- bandage_walk_steps(gfa)
  expect_equal(pieces$walk, c("h:0-4", "h:0-4", "h:4-8", "h:4-8"))
  expect_equal(pieces$end, c(0, 0, 4, 4))
  expect_equal(pieces$pass, c(0, 0, 0, 1))
})

test_that("a block's nodes are those off the reference under its stretch of the first row that walks it", {
  rows <- list(
    reference = "ref#0#c",
    rows = data.frame(
      row = 0:2, name = c("ref#0#c", "h1#1#c", "h2#1#c"), contigStart = c(0, 100, 0),
      linked = TRUE
    ),
    blocks = data.frame(row = c(2, 1), xmin = c(0, 10), xmax = c(5, 30), letter = "A")
  )
  steps <- data.frame(
    walk = c(rep("ref#0#c:0-20", 2), rep("h1#1#c:100-140", 4)),
    node = c("r1", "r2", "r1", "b1", "b2", "r2"),
    start = c(0, 10, 0, 10, 20, 30), end = c(10, 20, 10, 20, 30, 40)
  )
  expect_equal(block_nodes(rows, steps), data.frame(letter = "A", node = c("b1", "b2")))

  split <- list(
    reference = "ref[0-30]",
    rows = data.frame(row = 0:1, name = c("ref[0-30]", "h1[100-120]"), contigStart = c(0, 100), linked = TRUE),
    blocks = data.frame(row = 1, xmin = c(0, 30), xmax = c(10, 40), letter = "A")
  )
  pieces <- data.frame(
    walk = c("ref[0-30]", "h1[100-120]", "h1[100-120]", "h1[120-140]", "h1[120-140]"),
    node = c("r1", "b1", "r1", "x", "b2"),
    start = c(0, 0, 10, 0, 10), end = c(30, 10, 20, 10, 20)
  )
  expect_equal(block_nodes(split, pieces)$node, c("b1", "b2"))

  # and one whose bar holds 50 bp away from the window, drawn 5 wide, before
  # the block: the block's stretch is where the bar draws it
  broken <- rows
  broken$breaks <- data.frame(row = 1, at = 0, bp = 50, drawn = 5)
  steps_past <- steps
  steps_past$start[steps_past$walk == "h1#1#c:100-140"] <- steps_past$start[steps_past$walk == "h1#1#c:100-140"] + 50
  steps_past$end[steps_past$walk == "h1#1#c:100-140"] <- steps_past$end[steps_past$walk == "h1#1#c:100-140"] + 50
  expect_equal(block_nodes(broken, steps_past), data.frame(letter = "A", node = c("b1", "b2")))
})

test_that("a row keeps its breaks where its walk's stated span, which its steps do not fill, gives it no contig", {
  segment <- function(id, bp) paste0("S\t", id, "\t", strrep("A", bp))
  gfa <- tempfile(fileext = ".gfa")
  writeLines(c(
    segment("f0", 50), segment("a", 100), segment("b", 100), segment("f1", 50), segment("far", 5000), segment("g", 50),
    "W\tREF\t0\tchr1\t0\t5350\t>f0>a>b>f1>far>g",
    "W\tH\t1\tctg\t0\t9999\t>f0>a>f1>far>g>a>b>f1"
  ), gfa)
  rows <- bandage_walk_rows(gfa, region = "chr1:51-250")
  expect_true(is.na(rows$rows$contig[2]))
  expect_equal(rows$breaks, data.frame(row = 1L, at = 100L, bp = 5100L, drawn = 3L))
})

test_that("a row's contig positions are drawn past its breaks, and inside one in proportion", {
  breaks <- data.frame(row = 0, at = c(10, 100), bp = c(40, 20), drawn = c(4, 4))
  expect_equal(drawn_along(c(5, 10, 30, 50, 90, 110, 130), breaks), c(5, 10, 12, 14, 54, 66, 78))
})

test_that("a walk file cuts the walks under a region", {
  region <- "chr:1004500-1004961"
  gfa <- bandage_gfa(walk_file, region, context = 0)
  expect_match(gfa, "\nW\t")
  w <- bandage_walk_rows(walk_file, region, context = 0)
  expect_setequal(w$rows$sample, bandage_walk_rows(pggb)$rows$sample)
  expect_s3_class(bandage_layout(walk_file, region = region), "bandage_layout")
})

test_that("a walk file cut keeps the browser readers' context unless given one", {
  region <- "chr:1004700-1004750"
  cut <- bandage_gfa(walk_file, region)
  expect_identical(cut, bandage_gfa(walk_file, region, context = 1000))
  expect_false(identical(cut, bandage_gfa(walk_file, region, context = 0)))
})

test_that("a walk file cut keeps the haplotypes asked for, and names its sequences for one it lacks", {
  w <- bandage_walk_rows(walk_file, "chr:1004500-1004961", haplotypes = "IAI39", context = 0)
  expect_setequal(w$rows$sample, c("K12", "IAI39"))
  expect_error(
    bandage_layout(walk_file, region = "chrZ:1-100"),
    "no sequence chrZ on K12; it holds K12#1#chr"
  )
})

test_that("a walk file of format 7 asks for a rebuild", {
  old <- test_path("testdata", "ecoli_pggb_format7.K12.walks.gz")
  expect_error(
    bandage_walk_rows(old, "chr:1004500-1004961"),
    "format 7; .* rebuild it with gfa-to-tabix 5.0 or later"
  )
})

test_that("a walk the file abridged cuts in full, as from a file that did not", {
  abridged <- test_path("testdata", "ecoli_pggb_abridged.K12.walks.gz")
  expect_match(readLines(gzfile(abridged)), "\tabridged\t", all = FALSE)
  rows <- function(file) {
    w <- bandage_walk_rows(file, "chr:1004500-1004961", context = 0)$rows
    w[order(w$name), c("name", "bp", "linked")]
  }
  expect_equal(rows(abridged), rows(walk_file), ignore_attr = TRUE)
})

abridged_file <- test_path("testdata", "ecoli_pggb_abridged.K12.walks.gz")
abridged_region <- "chr:1004500-1004961"
abridged_rows <- function(...) bandage_walk_rows(abridged_file, abridged_region, ..., context = 0)
abridged_bp <- function(w) stats::setNames(w$rows$unloadedBp, w$rows$sample)[c("IAI39", "Sakai")]

LENGTH_ONLY <- "length only: sequence not read"

test_that('unabridged = "auto", the default, reads every haplotype in full where the cut fits, and says nothing', {
  expect_no_message(w <- abridged_rows())
  expect_equal(abridged_bp(w), c(IAI39 = 0, Sakai = 0))
  expect_false("abridged" %in% w$runs$kind)
  expect_equal(nrow(w$abridged$marks), 0)
  expect_equal(w$abridged$count, "")
  expect_equal(w$runs, abridged_rows(unabridged = "auto")$runs)
  expect_equal(w$runs, abridged_rows(unabridged = "AUTO")$runs)
})

test_that("unabridged = TRUE reads every haplotype in full", {
  expect_no_message(w <- abridged_rows(unabridged = TRUE))
  expect_equal(w$runs, abridged_rows()$runs)
})

test_that("unabridged = FALSE reads none, their stretches off the reference the kind abridged, counted in the key and worded inside the mark, and says nothing", {
  expect_no_message(w <- abridged_rows(unabridged = FALSE))
  expect_equal(abridged_bp(w), c(IAI39 = 11, Sakai = 6))
  expect_true("abridged" %in% w$runs$kind)
  expect_false(any(grepl("length only", levels(w$runs$kind))))
  expect_equal(w$abridged$label, LENGTH_ONLY)
  expect_equal(w$abridged$count, "2 of 4 haplotypes")
  expect_equal(sum(w$abridged$marks$bp), 17)
  expect_equal(w$abridged$marks$text, paste(w$abridged$marks$bp, "bp \u00b7 length only"))
  expect_equal(w$abridged$marks$short, paste(w$abridged$marks$bp, "bp"))
  outline <- ggplot2::ggplot_build(autoplot(w))$plot$scales$get_scales("colour")
  expect_equal(
    outline$get_labels()[as.vector(outline$get_breaks()) == "abridged"],
    paste0(LENGTH_ONLY, "\n2 of 4 haplotypes")
  )
})

test_that("unabridged takes names by sample, haplotype or full walk name, reads them and then as many others as fit", {
  for (name in c("IAI39", "IAI39#1", "IAI39#1#chr")) {
    expect_no_message(w <- abridged_rows(unabridged = name))
    expect_equal(abridged_bp(w), c(IAI39 = 0, Sakai = 0))
  }
  expect_no_message(w <- abridged_rows(unabridged = c("IAI39", "Sakai#1")))
  expect_equal(abridged_bp(w), c(IAI39 = 0, Sakai = 0))
})

test_that("every function that cuts a walk file takes unabridged", {
  placeholders <- function(gfa) sum(grepl("\tnl:i:1", strsplit(gfa, "\n", fixed = TRUE)[[1]]))
  expect_equal(placeholders(bandage_gfa(abridged_file, abridged_region, context = 0)), 0)
  expect_gt(placeholders(bandage_gfa(abridged_file, abridged_region, unabridged = FALSE, context = 0)), 0)
  steps <- function(...) nrow(bandage_walk_steps(abridged_file, abridged_region, ..., context = 0))
  expect_lt(steps(unabridged = FALSE), steps())
  key <- function(...) bandage_layout(abridged_file, region = abridged_region, ..., sites = list(small = list(show = TRUE)), context = 0)$graph_key
  expect_false(LENGTH_ONLY %in% key()$text)
  expect_no_message(none <- key(unabridged = FALSE))
  expect_match(none$under[none$text == LENGTH_ONLY], "^2 of 4 haplotypes")
  expect_false(LENGTH_ONLY %in% key(unabridged = "IAI39")$text)
})

without_bytes_read_only_in_full <- function(code) {
  real <- fetch_range
  seen <- character()
  recorded <- function(unabridged) {
    seen <<- character()
    abridged_rows(unabridged = unabridged)
    seen
  }
  with_mocked_bindings(
    detail <- setdiff(recorded(TRUE), recorded(FALSE)),
    fetch_range = function(location, position, length) {
      seen <<- c(seen, paste(position, length))
      real(location, position, length)
    }
  )
  spans <- do.call(rbind, lapply(strsplit(detail, " ", fixed = TRUE), as.numeric))
  with_mocked_bindings(
    code,
    fetch_range = function(location, position, length) {
      if (any(position >= spans[, 1] & position < spans[, 1] + spans[, 2])) stop("network down")
      real(location, position, length)
    }
  )
}

test_that('under "auto" a haplotype whose sequence cannot be read stays length only, and a message says so', {
  without_bytes_read_only_in_full({
    expect_message(
      w <- abridged_rows(),
      paste0(
        "^2 of 4 haplotypes are drawn as length only over chr:1004500-1004961: .*\n",
        "IAI39#1's sequence could not be read \\(network down\\)\\.\nSakai#1's sequence could not be read \\(network down\\)\\.\n$"
      )
    )
    expect_equal(abridged_bp(w), c(IAI39 = 11, Sakai = 6))
    expect_equal(w$abridged$count, "2 of 4 haplotypes")
    expect_equal(w$abridged$label, LENGTH_ONLY)
    expect_message(bandage_gfa(abridged_file, abridged_region, context = 0), "Sakai#1's sequence could not be read")
    expect_message(
      bandage_layout(abridged_file, region = abridged_region, context = 0),
      "Sakai#1's sequence could not be read"
    )
    expect_no_message(abridged_rows(unabridged = FALSE))
  })
})

test_that("a haplotype asked for whose sequence could not be read is an error in the reader's words", {
  without_bytes_read_only_in_full({
    expect_error(
      abridged_rows(unabridged = "Sakai"),
      "^Sakai's sequence could not be read \\(network down\\), so it stays length only\\.$"
    )
    expect_error(
      abridged_rows(unabridged = list(only = "Sakai")),
      "^Sakai's sequence could not be read \\(network down\\), so it stays length only\\.$"
    )
    expect_error(
      abridged_rows(unabridged = TRUE),
      "^The sequence of IAI39#1 and Sakai#1 could not be read \\(network down\\), so they stay length only\\.$"
    )
    expect_error(
      bandage_layout(abridged_file, region = abridged_region, unabridged = "IAI39#1", context = 0),
      "^IAI39#1's sequence could not be read"
    )
    expect_error(bandage_gfa(abridged_file, abridged_region, unabridged = "all", context = 0), "so they stay length only")
  })
})

own_ends <- test_path("testdata", "ownends.R.walks.gz")
own_rows <- function(...) bandage_walk_rows(own_ends, "c:1-30", ..., context = 0)
own_layout <- function(...) bandage_layout(own_ends, region = "c:1-30", ..., context = 0)

# The cut held to so many steps of haplotypes read in full, which a figure's
# cut has no limit on: what a region too large to read whole returns
local_step_limit <- function(steps, env = parent.frame()) {
  real <- walk_request
  local_mocked_bindings(
    walk_request = function(...) c(real(...), list(limits = list(unabridgedStepBudget = steps))),
    .env = env
  )
}

test_that("a haplotype read for certain that does not fit is the reader's error, and one auto or a list of names leaves is listed in a message", {
  expect_no_message(own_rows())
  local_step_limit(6)
  expect_error(
    own_rows(unabridged = TRUE),
    "^Not every haplotype can be read in full here: 4 of 8 stay length only\\. Show fewer haplotypes\\.$"
  )
  expect_error(
    own_layout(unabridged = c("X#1", "Y#1")),
    "^Y#1 is too large to read in full here, so it stays length only\\. Show fewer haplotypes\\.$"
  )
  expect_error(
    bandage_gfa(own_ends, "c:1-30", unabridged = list(only = "Y#1"), context = 0),
    "Y#1 is too large to read in full here, so it stays length only.",
    fixed = TRUE
  )
  expect_message(
    auto <- own_rows(),
    paste(
      "4 of 8 haplotypes are drawn as length only over c:1-30: the sequence there was not read, to keep the cut small.",
      "- Y#1: 40 bp", "- S#1: 70 kb", "- Z#1: 10 bp", "- V#1: 20 bp",
      'unabridged = c("Y#1") reads the ones you name; unabridged = TRUE reads every one and can be slow.',
      sep = "\n"
    ),
    fixed = TRUE
  )
  expect_equal(auto$abridged$count, "4 of 8 haplotypes")
  expect_equal(auto$abridged$label, LENGTH_ONLY)
  expect_message(named <- own_rows(unabridged = "S#1"), "- Y#1: 40 bp\n- X#1: 30 bp\n- Z#1: 10 bp\n- V#1: 20 bp", fixed = TRUE)
  expect_equal(named$rows$unloadedBp[named$rows$label == "S#1"], 0)
  expect_message(g <- own_layout(), "^4 of 8 haplotypes are drawn as length only over c:1-30")
  expect_equal(
    g$graph_key$under[g$graph_key$text == LENGTH_ONLY],
    "4 of 8 haplotypes"
  )
})

test_that("a haplotype left length only to make room for those read in full is the reader's error of its own where it was asked for", {
  local_step_limit(10)
  expect_message(named <- own_rows(unabridged = "S#1"), "4 of 8 haplotypes are drawn as length only over c:1-30", fixed = TRUE)
  expect_equal(named$abridged$label, LENGTH_ONLY)
  expect_true("abridged" %in% named$runs$kind)
  expect_no_message(only <- own_layout(unabridged = list(only = "Y#1")))
  expect_equal(
    only$graph_key$under[only$graph_key$text == LENGTH_ONLY],
    "4 of 8 haplotypes"
  )
  expect_error(
    own_rows(unabridged = c("X#1", "Y#1")),
    "^Y#1 stays length only to make room for the haplotypes read in full\\. Read fewer haplotypes in full\\.$"
  )
  expect_error(
    own_layout(unabridged = TRUE),
    "^Not every haplotype can be read in full here: 4 of 8 stay length only\\. Read fewer haplotypes in full\\.$"
  )
})

test_that("haplotypes asked for that are too large and those left to make room get a sentence each", {
  local_step_limit(6)
  expect_error(
    bandage_gfa(own_ends, "c:1-30", unabridged = c("X#1", "Y#1", "S#1", "Z#1"), context = 0),
    "Y#1 is too large to read in full here, so it stays length only. Show fewer haplotypes. S#1 and Z#1 stay length only to make room for the haplotypes read in full. Read fewer haplotypes in full.",
    fixed = TRUE
  )
})

test_that("a name in unabridged that matches no haplotype of the cut is an error that names it and how to name one", {
  expect_error(
    own_rows(unabridged = c("Nope", "Y#2", "S")),
    'No haplotype over c:1-30 matches "Nope" or "Y#2" in unabridged: name each by sample ("P"), haplotype ("P#1") or sequence ("P#1#c")',
    fixed = TRUE
  )
  expect_error(own_layout(unabridged = list(only = "S#2")), 'matches "S#2" in unabridged', fixed = TRUE)
  expect_error(own_layout(data = list(unabridged = list(only = list("S#2")))), 'matches "S#2" in unabridged', fixed = TRUE)
  expect_error(
    bandage_gfa(own_ends, "c:1-30", haplotypes = "X#1", unabridged = "S#1", context = 0),
    'matches "S#1" in unabridged',
    fixed = TRUE
  )
  expect_error(own_rows(unabridged = c("S#1", "none")), 'matches "none" in unabridged', fixed = TRUE)
})

test_that("list(only = ) reads the haplotypes it names and no others, and says nothing of the rest", {
  expect_no_message(w <- own_rows(unabridged = list(only = c("S#1", "X"))))
  expect_equal(w$abridged$count, "3 of 8 haplotypes")
  expect_equal(w$rows$unloadedBp[w$rows$label %in% c("S#1", "X#1")], c(0, 0))
  expect_true(all(w$rows$unloadedBp[w$rows$label %in% c("Y#1", "Z#1")] > 0))
  # beside S#1's 70 kb the rest are too small to draw unless asked for
  expect_no_message(g <- own_layout(unabridged = list(only = "S#1"), sites = list(small = list(show = TRUE))))
  expect_match(g$graph_key$under[g$graph_key$text == LENGTH_ONLY], "^4 of 8 haplotypes")
  expect_identical(g$spec$data$unabridged, list(only = list("S#1")))
  expect_identical(bandage_spec(autoplot(g))$data$unabridged, list(only = list("S#1")))
  for (bad in list(list(only = character()), list(only = NA_character_), list(only = 1),
                   list(only = "S#1", others = "X#1"), list())) {
    expect_error(own_rows(unabridged = bad), "or list(only = ) such a vector, to read no others", fixed = TRUE)
  }
})

test_that('a lone "all" or "none" in any case is TRUE or FALSE, and prints as they do', {
  expect_no_message(none <- own_rows(unabridged = "None"))
  expect_equal(none, own_rows(unabridged = FALSE))
  expect_equal(none$abridged$count, "5 of 8 haplotypes")
  expect_equal(own_rows(unabridged = "ALL"), own_rows(unabridged = TRUE))
  local_step_limit(6)
  expect_error(own_rows(unabridged = "all"), "Not every haplotype can be read in full here")
  expect_no_message(own_rows(unabridged = "none"))
})

test_that("unabridged reaches the reader and the spec as their own values, never as a logical", {
  expect_equal(unabridged_option("Auto"), "auto")
  expect_equal(unabridged_option(TRUE), "all")
  expect_equal(unabridged_option(FALSE), "none")
  expect_equal(unabridged_option("All"), "all")
  expect_equal(unabridged_option("NONE"), "none")
  expect_equal(unabridged_option("HG002"), list("HG002"))
  expect_equal(unabridged_option(c("HG002", "auto")), list("HG002", "auto"))
  expect_equal(unabridged_option(c("all", "none")), list("all", "none"))
  expect_equal(unabridged_option(c("true", "HG002")), list("true", "HG002"))
  expect_equal(unabridged_option(list("HG002", "HG00097#1")), list("HG002", "HG00097#1"))
  expect_equal(unabridged_option(list(only = "HG002")), list(only = list("HG002")))
  expect_equal(unabridged_option(list(only = list("HG002", "none"))), list(only = list("HG002", "none")))
  sent <- NULL
  real <- walk_request
  local_mocked_bindings(walk_request = function(...) {
    sent <<- c(sent, list(real(...)$unabridged))
    real(...)
  })
  abridged_rows()
  abridged_rows(unabridged = TRUE)
  abridged_rows(unabridged = FALSE)
  bandage_gfa(abridged_file, abridged_region, unabridged = "IAI39", context = 0)
  bandage_layout(abridged_file, region = abridged_region, unabridged = list(only = "IAI39"), context = 0)
  expect_identical(sent, list("auto", "all", "none", list("IAI39"), list(only = list("IAI39"))))
})

test_that("the message for haplotypes drawn as length only is the reader's: a count over the region, five of them, the rest counted, and what to ask for", {
  walk <- function(i, status = "loadable", ...) {
    list(
      name = sprintf("S%d#1#chr6", i), haplotype = sprintf("S%d#1", i), bp = i * 1000, fragmentBp = i * 1000,
      status = status, ...
    )
  }
  said <- function(walks) {
    engine()$call("bandage.lengthOnlyMessage", list(walks = walks, haplotypes = 90), "chr6:1-1000")
  }
  expect_equal(said(list()), "")
  expect_equal(said(list(list(name = "S1#1#chr6", haplotype = "S1#1", bp = 0, fragmentBp = 0, status = "full"))), "")
  expect_equal(
    said(lapply(1:7, walk)),
    paste(
      "7 of 90 haplotypes are drawn as length only over chr6:1-1000: the sequence there was not read, to keep the cut small.",
      "- S1#1: 1.0 kb", "- S2#1: 2.0 kb", "- S3#1: 3.0 kb", "- S4#1: 4.0 kb", "- S5#1: 5.0 kb", "- and 2 more",
      'unabridged = c("S1#1") reads the ones you name; unabridged = TRUE reads every one and can be slow.',
      sep = "\n"
    )
  )
  expect_match(said(list(walk(1, "tooLarge"))), "^1 of 90 haplotypes is drawn as length only over chr6:1-1000")
  mixed <- said(list(walk(1), walk(2, "failed", error = "network down")))
  expect_match(mixed, "^2 of 90 haplotypes are drawn")
  expect_match(mixed, "\nS2#1's sequence could not be read \\(network down\\)\\.$")
  for (text in c(said(lapply(1:7, walk)), mixed)) {
    expect_false(grepl("\\byet\\b|abridged walk|\\bsteps\\b|budget|\\btile|skipped|expand", text))
  }
  expect_message(say_length_only("7 of 90 haplotypes"), "^7 of 90 haplotypes\n$")
  expect_no_message(say_length_only(""))
})

test_that("a layout's unabridged and its data's are one option, stated in the spec in the grammar's values, and refused where they differ", {
  layout <- function(...) bandage_layout(abridged_file, region = abridged_region, ..., sites = list(small = list(show = TRUE)), context = 0)
  expect_null(layout()$spec$data$unabridged)
  expect_null(layout(unabridged = "AUTO")$spec$data$unabridged)
  expect_identical(layout(unabridged = FALSE)$spec$data$unabridged, "none")
  expect_identical(layout(unabridged = TRUE)$spec$data$unabridged, "all")
  from_data <- layout(data = list(unabridged = "none"))
  expect_identical(from_data$spec$data$unabridged, "none")
  expect_true(LENGTH_ONLY %in% from_data$graph_key$text)
  expect_identical(layout(data = list(unabridged = FALSE))$spec$data$unabridged, "none")
  named <- layout(data = list(unabridged = "IAI39"))
  expect_identical(named$spec$data$unabridged, list("IAI39"))
  expect_identical(bandage_spec(autoplot(named))$data$unabridged, list("IAI39"))
  expect_identical(layout(data = list(unabridged = list("IAI39")))$spec$data$unabridged, list("IAI39"))
  only <- layout(data = list(unabridged = list(only = list("IAI39"))))
  expect_identical(only$spec$data$unabridged, list(only = list("IAI39")))
  expect_identical(only$meta$spec$data$unabridged, list(only = list("IAI39")))
  expect_match(only$graph_key$under[only$graph_key$text == LENGTH_ONLY], "^1 of 4 haplotypes")
  expect_identical(layout(unabridged = FALSE, data = list(unabridged = "none"))$spec$data$unabridged, "none")
  expect_error(layout(unabridged = TRUE, data = list(unabridged = "none")), "state different haplotypes")
  expect_error(layout(data = list(expand = "IAI39")), "expand")
})

test_that("unabridged refuses what is not a word, a flag, names or list(only = ) names, naming each, and the strings for a flag", {
  for (bad in list(NA, 3, NULL, character(), c(TRUE, FALSE), NA_character_, "", list(1), list(only = list()))) {
    expect_error(
      abridged_rows(unabridged = bad),
      '`unabridged` is "auto"; TRUE or "all"; FALSE or "none"; a character vector of haplotypes to read in full, each a sample, a sample#haplotype or a full walk name, such as c("HG002", "HG00097#1"); or list(only = ) such a vector, to read no others; it was',
      fixed = TRUE
    )
  }
  expect_error(bandage_gfa(pggb, unabridged = 3), "`unabridged` is")
  expect_error(abridged_rows(unabridged = "true"), '`unabridged = "true"` is a string: write `unabridged = TRUE`', fixed = TRUE)
  expect_error(abridged_rows(unabridged = "False"), '`unabridged = "False"` is a string: write `unabridged = FALSE`', fixed = TRUE)
  expect_error(
    bandage_layout(abridged_file, region = abridged_region, data = list(unabridged = "false")),
    "write `unabridged = FALSE`"
  )
})

test_that("a region is a 1-based locus on a GFA and a walk file alike", {
  expect_equal(
    bandage_layout(pggb, region = "K12#1#chr:1004501-1004961")$spec$data$region,
    "K12#1#chr:1004500-1004961"
  )
  expect_equal(
    graph_source(walk_file, "chr:1004501-1004961", NULL, "auto", 0)$source$walks[c("refName", "start", "end")],
    list(refName = "chr", start = 1004500, end = 1004961)
  )
  g <- bandage_layout(walk_file, region = "chr:1004600-1004600", context = 50)
  expect_s3_class(g, "bandage_layout")
  expect_equal(g$spec$data[c("format", "region", "context")], list(format = list(type = "walks"), region = "chr:1004599-1004600", context = 50))
  expect_equal(g$meta$spec$data$region, "K12#1#chr:1004599-1004600")
})

records <- test_path("testdata", "records.GRCh38.walks.gz")

test_that("a gap in a walk row says what the walk file's departures state of it", {
  w <- bandage_walk_rows(records, "chr1:1001-5000", context = 0)
  gaps <- w$runs[w$runs$gap, ]
  expect_equal(as.character(gaps$kind[gaps$label == "HG003#1"]), "not drawn")
  expect_match(w$rows$readout[w$rows$label == "HG003#1"], ", of which 1.0 kb not drawn$")
  expect_no_match(w$rows$readout[w$rows$label == "HG003#1"], "near")
  # HG002 leaves GRCh38 after 2 kb and rejoins it at 3 kb, with 2 kb of its
  # own: 1.3 kb between its W lines, and 700 bp on a node the cut did not
  # read, in an order the file does not state, so one gap holds both
  expect_equal(
    as.character(gaps$kind[gaps$label == "HG002#1"]),
    "not drawn or left out of graph"
  )
  expect_equal(gaps$bp[gaps$label == "HG002#1"], 2000)
  expect_equal(
    w$rows$readout[w$rows$label == "HG002#1"],
    "5.0 kb (+1.0 kb), of which 1.3 kb left out of graph, 700 bp own sequence not drawn"
  )
  expect_no_error(ggplot2::ggplot_gtable(ggplot2::ggplot_build(ggplot2::autoplot(w))))
})

test_that("a layout of a walk file keys a walk by what its departures state", {
  g <- bandage_layout(records, region = "chr1:1001-5000", walks = "HG002#1", context = 0)
  expect_equal(g$keys$note, ", 1.3 kb left out of graph, 700 bp own sequence not drawn")
})

link_lines <- function(gfa) grep("^L\t", strsplit(gfa, "\n", fixed = TRUE)[[1]], value = TRUE)

test_that("a walk file cut lists the links its haplotypes walk unless asked for more", {
  cut <- function(...) bandage_gfa(records, "chr1:1-10000", haplotypes = "HG002#1", context = 0, ...)
  expect_equal(graph_source(records, "chr1:1-10000", "HG002#1", "auto", 0)$source$walks$links, "walked")
  expect_identical(cut(), cut(links = "walked"))
  unset <- graph_source(records, "chr1:1-10000", "HG002#1", "auto", 0)$source$walks
  unset$links <- NULL
  expect_identical(engine()$call("bandage.cutWalks", unset, await = TRUE)$gfa, cut())
})

test_that("data.links \"between\" adds the links another haplotype takes between the cut's nodes", {
  cut <- function(links) bandage_gfa(records, "chr1:1-10000", haplotypes = "HG002#1", context = 0, links = links)
  expect_equal(graph_source(records, "chr1:1-10000", "HG002#1", "auto", 0, "between")$source$walks$links, "between")
  walked <- link_lines(cut("walked"))
  between <- link_lines(cut("between"))
  only_hg003_walks <- c("L\t3\t+\t19\t+\t0M", "L\t20\t+\t4\t+\t0M")
  expect_setequal(setdiff(between, walked), only_hg003_walks)
  expect_length(setdiff(walked, between), 0)
  drawn <- function(links) {
    bandage_layout(
      records, region = "chr1:1-10000", haplotypes = "HG002#1", context = 0,
      sites = list(small = list(show = TRUE)), data = list(links = links)
    )
  }
  expect_setequal(drawn("between")$nodes$name, drawn("walked")$nodes$name)
  expect_gt(length(unique(drawn("between")$edges$edge)), length(unique(drawn("walked")$edges$edge)))
})

test_that("links takes gfa-tabix's two words and no other, and walk rows and steps take none", {
  expect_error(bandage_gfa(records, "chr1:1-10000", links = "all"), "should be one of")
  expect_error(bandage_layout(records, region = "chr1:1-10000", data = list(links = "none")), "data.links")
  expect_error(bandage_layout(pggb, links = "walked"), "links")
  expect_false("links" %in% names(formals(bandage_walk_rows)))
  expect_false("links" %in% names(formals(bandage_walk_steps)))
})

test_that("the rows' axis counts in bp, kb or Mb by the longest bar", {
  axis <- function(w) ggplot2::autoplot(w)$scales$get_scales("x")
  short <- axis(bandage_walk_rows(pggb))
  expect_equal(short$name, "bp along the row")
  expect_equal(short$labels(c(0, 200, 400)), c("0", "200", "400"))
  long <- axis(bandage_walk_rows(records, "chr1:1001-5000", context = 0))
  expect_equal(long$name, "kb along the row")
  expect_equal(long$labels(c(0, 2000, 4000)), c("0", "2", "4"))
  expect_equal(axis_unit(3e6), list(name = "Mb", bp = 1e6))
})

test_that("the room past the bars fits the line reaching furthest", {
  rows <- data.frame(xmax = c(100, 50), line = c("1 kb", strrep("x", 80)))
  expect_equal(readout_room(rows, 100), 0.3)
  rows$xmax[2] <- 100
  rows$line[2] <- strrep("x", 50)
  expect_equal(readout_room(rows, 100), 0.01 + 50 * 0.007)
  rows$line[2] <- strrep("x", 200)
  expect_equal(readout_room(rows, 100), 0.5)
})

test_that("a line with too little room stays on one line, cut by whole parts, and says so", {
  text <- "\u2265 7.0 kb \u00b7 // 1.3 kb \u00b7 no ribbons"
  expect_equal(fit_readout(text, 200, nchar), text)
  expect_equal(fit_readout(text, 25, nchar), "\u2265 7.0 kb \u00b7 // 1.3 kb \u00b7 \u2026")
  expect_equal(fit_readout(text, 12, nchar), "\u2265 7.0 kb \u00b7 \u2026")
  expect_equal(fit_readout(text, 0, nchar), "\u2265 7.0 kb \u00b7 \u2026")
  expect_equal(fit_readout("31 kb", 3, nchar), "31 kb")
  expect_equal(fit_readout("", 0, nchar), "")
  expect_equal(fit_readout("120 kb (+45 kb) \u00b7 not compared", 5, nchar), "120 kb (+45 kb) \u00b7 \u2026")
  expect_false(any(grepl("\n", vapply(c(200, 25, 12, 0), function(room) fit_readout(text, room, nchar), ""))))
})

test_that("no line is drawn past the plot's right edge, however narrow the plot", {
  w <- bandage_walk_rows(test_path("testdata", "orient.GRCh38.walks.gz"), "chr1:2001-8000", context = 1000)
  expect_true(any(grepl(PART, w$rows$line, fixed = TRUE)))
  readouts <- function(inches) {
    grDevices::pdf(NULL, width = inches, height = 4)
    on.exit(grDevices::dev.off())
    gt <- ggplot2::ggplotGrob(autoplot(w))
    panel <- gt$grobs[[which(gt$layout$name == "panel")]]
    key <- Filter(function(c) inherits(c, "bandage_readouts"), panel$children)[[1]]
    wide <- inches - sum(grid::convertWidth(gt$widths[-unique(gt$layout$l[gt$layout$name == "panel"])], "inches", valueOnly = TRUE))
    grid::pushViewport(grid::viewport(width = grid::unit(wide, "inches")))
    text <- grid::makeContent(key)$children[[1]]
    ends <- grid::convertWidth(text$x, "inches", valueOnly = TRUE) +
      vapply(text$label, function(l) grid::convertWidth(grid::grobWidth(grid::textGrob(l, gp = text$gp)), "inches", valueOnly = TRUE), 0)
    list(label = text$label, over = max(ends) - wide)
  }
  expect_equal(readouts(14)$label, w$rows$line)
  narrow <- readouts(5)
  expect_lte(narrow$over, 0)
  expect_false(identical(narrow$label, w$rows$line))
  expect_false(any(grepl("\n", narrow$label)))
  expect_true(all(startsWith(w$rows$line, sub(paste0(PART, ELLIPSIS), "", narrow$label, fixed = TRUE))))
})

# REF walks seven 1 kb nodes, DEL >1>6>7, INS >1>8>6>7 through a 2 kb node of
# its own, and SNP >1>2>3>5>6>7, so none steps on chr1:3000-4000
stepless <- test_path("testdata", "stepless.REF.walks.gz")

test_that("a haplotype with no step on the reference across the window draws as a stepless row", {
  w <- bandage_walk_rows(stepless, "chr1:3201-3800", context = 0)
  expect_equal(w$rows$label, c("REF#0", "DEL#1", "INS#1", "SNP#1"))
  expect_equal(w$rows$stepless, c(FALSE, TRUE, TRUE, TRUE))
  expect_equal(w$rows$offReferenceBp, c(0, 0, 2000, 0))
  gaps <- w$runs[w$runs$row > 0, ]
  expect_equal(as.character(gaps$kind), rep("no step on the reference", 3))
  expect_equal(gaps$xmax - gaps$xmin, rep(w$rows$bp[1], 3))
  expect_equal(w$rows$xmax, rep(w$rows$bp[1], 4))
  expect_equal(w$rows$readout[-1], c(
    "no step on REF across 4.0 kb",
    "no step on REF across 4.0 kb · 2.0 kb of its own",
    "no step on REF across 1.0 kb"
  ))
  expect_equal(bandage_walk_rows(stepless, "chr1:3201-3800", "DEL", context = 0)$rows$label, c("REF#0", "DEL#1"))
  expect_no_error(ggplot2::ggplot_gtable(ggplot2::ggplot_build(ggplot2::autoplot(w))))
})

test_that("a gap in a GFA's walk is not drawn, whatever its W lines' tags", {
  gfa <- function(...) {
    f <- tempfile(fileext = ".gfa")
    writeLines(c(
      paste0("S\t", 1:5, "\t*\tLN:i:1000"),
      paste0("L\t", 1:4, "\t+\t", 2:5, "\t+\t0M"),
      "W\tGRCh38\t0\tchr1\t0\t5000\t>1>2>3>4>5", ...
    ), f)
    f
  }
  plain <- bandage_walk_rows(gfa(
    "W\tHG002\t1\tchr1\t0\t2000\t>1>2",
    "W\tHG002\t1\tchr1\t3000\t5000\t>4>5"
  ), reference = "GRCh38#0#chr1")
  expect_equal(
    as.character(plain$runs$kind[plain$runs$gap]),
    "not drawn"
  )
  expect_match(plain$rows$readout[2], "1.0 kb not drawn$")
  tagged <- bandage_walk_rows(gfa(
    "W\tHG002\t1\tchr1\t0\t2000\t>1>2\tws:Z:end\twe:Z:break,bp=1000",
    "W\tHG002\t1\tchr1\t3000\t5000\t>4>5\tws:Z:break,bp=1000\twe:Z:end"
  ), reference = "GRCh38#0#chr1")
  expect_equal(tagged$runs, plain$runs)
})

test_that("a walk the graph lacks warns, naming the ones it has", {
  expect_warning(bandage_layout(pggb, walks = "K1"), "no walk named K1; the graph has K12#1")
})

test_that("the stress engine lays the graph out", {
  g <- bandage_layout(pggb, layout = list(engine = "stress"))
  expect_setequal(unique(g$nodes$node), unique(bandage_layout(pggb)$nodes$node))
})

test_that("a walk file whose directory states another file is refused by its size", {
  dir <- tempfile()
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  copy <- file.path(dir, "ecoli_pggb.K12.walks.gz")
  file.copy(walk_file, copy)
  file.copy(paste0(walk_file, ".idx"), paste0(copy, ".idx"))
  con <- file(copy, "ab")
  writeBin(as.raw(0), con)
  close(con)
  expect_error(
    bandage_walk_rows(copy, "chr:1004500-1004961"),
    sprintf("directory states %d bytes, the data holds %d", file.size(walk_file), file.size(copy))
  )
  expect_error(bandage_walk_rows(file.path(dir, "nowhere.K12.walks.gz"), "chr:1-100"), "nowhere.K12.walks.gz.idx does not exist")
})

# orient.GRCh38.gfa, bandage-core's fixture: HG01960#1 leaves chr1:2001-8000
# and comes back twice, each stretch away 1 kb drawn 90 bp wide, and walks
# 4 kb of it against GRCh38; HG00099#1's contig is stored back to front
orient <- test_path("testdata", "orient.GRCh38.walks.gz")

test_that("a region folded as its walks are read is the figure its cut gives", {
  figures <- function(file, region, ...) {
    file <- test_path("testdata", file)
    spec <- graph_spec(
      file, "force", NULL, NULL, NULL, 1000, NULL, region, NULL, NULL, "auto",
      NULL, NULL, list(...)
    )
    walks <- graph_source(file, region, NULL, "auto", NULL)$source$walks
    drawn <- function(walks) {
      engine()$call(
        "(source, spec) => bandage.figure(source, 'n', spec).then(JSON.stringify)",
        list(walks = walks), spec,
        await = TRUE
      )
    }
    list(
      folds = engine()$call(
        "(walks, spec) => bandage.foldedCut(walks, spec).then(cut => cut !== undefined)",
        walks, spec,
        await = TRUE
      ),
      # a request with limits is always cut
      same = identical(drawn(walks), drawn(c(walks, list(limits = list(nodeLimit = 1e6)))))
    )
  }
  fold <- list(list(type = "fold", threshold = 100))
  both <- list(folds = TRUE, same = TRUE)
  expect_equal(figures("orient.GRCh38.walks.gz", "chr1:1-10000", transform = fold), both)
  expect_equal(figures("records.GRCh38.walks.gz", "chr1:1-10000", transform = fold), both)
  expect_equal(figures("stepless.REF.walks.gz", "chr1:1-9000", transform = fold), both)
  expect_equal(
    figures("ecoli_pggb_abridged.K12.walks.gz", "chr:1004500-1004961", transform = fold), both
  )
  expect_false(figures("orient.GRCh38.walks.gz", "chr1:1-10000")$folds)
  expect_error(
    bandage_layout(orient, region = "chr1:1-10000", unabridged = "HG9", transform = fold),
    "HG9"
  )
})

test_that("walk rows title their axis by what it is, sum each row's breaks in its line and draw keyed chevrons", {
  w <- bandage_walk_rows(orient, "chr1:2001-8000", context = 1000)
  p <- ggplot2::autoplot(w)
  built <- ggplot2::ggplot_build(p)
  expect_equal(p$scales$get_scales("x")$name, "kb along the row, breaks shortened")
  held <- w$runs[!is.na(w$runs$heldBp), ]
  expect_true(all(held$heldBp > held$bp))
  away <- tapply(held$heldBp, held$label, sum)
  lines <- stats::setNames(w$rows$line, w$rows$label)[names(away)]
  expect_equal(unname(sub(".*// (\\S+ \\S+).*", "\\1", lines)), unname(vapply(away, function(bp) sprintf("%.1f kb", bp / 1000), "")))
  expect_null(built$plot$scales$get_scales("linewidth"))
  readouts <- Filter(function(l) inherits(l$geom, "GeomBandageReadout"), p$layers)
  expect_equal(readouts[[1]]$data$label, w$rows$line)
  expect_equal(
    as.vector(built$plot$scales$get_scales("linetype")$get_breaks()),
    "walked against GRCh38 chr1's direction"
  )
  expect_equal(as.character(unique(held$kind)), "away from the window")
  # the chevron layers map their key to a linetype; the breaks' segments keep the default
  chevrons <- Filter(function(d) all(c("xend", "yend") %in% names(d)) && is.character(d$linetype), built$data)
  rows_with <- unique(round(unlist(lapply(chevrons, function(d) d$y))))
  reversed <- w$rows$row[w$rows$label %in% c("HG01960#1", "HG00099#1")]
  expect_true(all((nrow(w$rows) - reversed) %in% rows_with))
  # and a row walked along GRCh38 throughout has none
  forward <- setdiff(w$rows$row, w$runs$row[w$runs$reversed %in% TRUE])
  expect_gt(length(forward), 0)
  expect_length(intersect(nrow(w$rows) - forward, rows_with), 0)
  expect_no_error(ggplot2::ggplot_gtable(built))
})

test_that("a line end's tip has its apex on the line's tip and its arms back along the line, one each side", {
  d <- data.frame(angle = 0, back = 4, side = 3)
  o <- tip_outline(d)
  expect_equal(o$dx[, 1], c(-4, 0, -4))
  expect_equal(o$dy[, 1], c(3, 0, -3))
  turned <- tip_outline(data.frame(angle = pi / 2, back = 4, side = 3))
  expect_equal(round(turned$dy[, 1], 9), c(-4, 0, -4))
})

test_that("a tip is drawn in its line's colour, a faded one opaque in that colour mixed with the background", {
  g <- bandage_layout(pggb, walks = lifted)
  g$tips <- data.frame(
    panel = g$nodes$panel[1], node = "1", x = 0, y = 0, angle = 0, back = 4,
    side = 3, width = 1, color = "#336699", alpha = 1, lifted = FALSE, fade = 0.3
  )
  t <- geom_bandage_tips(data = g, lifted = FALSE)$data
  expect_equal(drawn_ink(t$color, t$alpha, t$fade, "white"), ink("#336699", 0.3, "white"))
  expect_equal(nrow(geom_bandage_tips(data = g, lifted = TRUE)$data), 0)
})

test_that("ends.show = FALSE leaves the tips table empty, and the retired line_ends is refused", {
  expect_equal(nrow(bandage_layout(pggb, ends = list(show = FALSE))$tips), 0)
  expect_error(bandage_layout(pggb, line_ends = "stop"), "line_ends")
})

one_insertion <- function(walks) {
  gfa <- tempfile(fileext = ".gfa")
  writeLines(c(
    "S\ta\t*\tLN:i:20000", "S\tb\t*\tLN:i:20000", "S\tx\t*\tLN:i:30000",
    "L\ta\t+\tb\t+\t0M", "L\ta\t+\tx\t+\t0M", "L\tx\t+\tb\t+\t0M",
    "W\tref\t0\tchr\t0\t40000\t>a>b",
    sprintf("W\t%s\t1\tchr\t0\t70000\t>a>x>b", walks)
  ), gfa)
  gfa
}

test_that("a node table column colours nodes, and autoplot draws them", {
  gfa <- one_insertion(c("s1", "s2"))
  on.exit(unlink(gfa))
  g <- bandage_layout(
    gfa, data = list(reference = "ref", nodes = data.frame(node = "x", allele = "ins")),
    nodes = list(encoding = list(color = list(field = "allele")))
  )
  expect_true("allele" %in% names(g$nodes))
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(g)))
})

test_that("nodes coloured by the one sample stepping on them name each loop in that sample's colour, and autoplot draws them", {
  gfa <- one_insertion("s1")
  on.exit(unlink(gfa))
  by_sample <- function(field) {
    bandage_layout(
      gfa, data = list(reference = "ref"),
      nodes = list(encoding = list(color = list(field = field))),
      labels = list(lengths = list(show = FALSE), loops = list(field = "sample"))
    )
  }
  g <- by_sample("sample")
  expect_equal(unique(g$nodes$sample[g$nodes$node == "x+"]), "s1")
  expect_true(all(is.na(g$nodes$sample[g$nodes$node != "x+"])))
  expect_match(g$labels$color[g$labels$text == "s1"], "^#[0-9a-f]{6}$")
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(g)))
  expect_equal(by_sample("length")$labels$color[g$labels$text == "s1"], "")
  walked <- by_sample("walk")
  expect_equal(unique(walked$nodes$walk[walked$nodes$node == "x+"]), "s1#1#chr")
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(walked)))
})

drawn_rings <- function(grob) {
  png(tempfile(fileext = ".png"))
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::grid.draw(grob)
  grid::grid.force()
  found <- grid::grid.get(grid::gPath("pathgrob"), grep = TRUE, global = TRUE)
  if (inherits(found, "grob")) list(found) else found
}

test_that("an exon outline is drawn as a gold box, its line outside the stretch at the ends as at the sides", {
  bed <- tempfile(fileext = ".bed")
  on.exit(unlink(bed))
  writeLines("chr\t1004670\t1004700\tgeneB\t0\t+", bed)
  rings <- drawn_rings(ggplot2::ggplotGrob(ggplot2::autoplot(thumbnail(walks = lifted, genes = bed))))
  expect_gt(length(rings), 0)
  expect_true(all(vapply(rings, function(r) r$gp$fill == "#daa520" && length(r$x) > 0, TRUE)))
  # a png is 480 px wide, so the stretch is 48 px
  level <- grid::gTree(
    d = data.frame(x = c(0.5, 0.6), y = c(0.5, 0.5), group = 1, width = 20, colour = "gold"),
    line = 2, cl = "bandage_exon_rings"
  )
  ring <- drawn_rings(level)[[1]]
  across <- function(v, convert) diff(range(convert(v, "inches", valueOnly = TRUE)))
  tall <- across(ring$y, grid::convertY)
  expect_equal(across(ring$x, grid::convertX) / tall, (480 / 10 * 96 / 72 + 4) / 20, tolerance = 0.01)
  expect_equal(length(unique(ring$id)), 2)
  expect_length(ring$x, 8)
})

test_that("a node table column of numbers is a number in the node table, coloured over its range, with NA as no value", {
  gfa <- tempfile(fileext = ".gfa")
  writeLines(c(
    "S\t100000\t*\tLN:i:500", "S\t2\t*\tLN:i:500", "S\t3\t*\tLN:i:500",
    "L\t100000\t+\t2\t+\t0M", "L\t2\t+\t3\t+\t0M"
  ), gfa)
  g <- bandage_layout(
    gfa,
    data = list(nodes = data.frame(node = c(100000, 2, 3), score = c(2, 10, NA), label = c("x", NA, "z"))),
    nodes = list(encoding = list(color = list(field = "score"))),
    labels = list(nodes = list(field = "label"))
  )
  score <- unique(g$nodes[c("name", "score")])
  expect_equal(score$score[match(c("100000", "2", "3"), score$name)], c(2, 10, NA))
  expect_equal(unlist(g$meta$spec$nodes$encoding$color$scale[c("domainMin", "domainMax")], use.names = FALSE), c(2, 10))
  expect_setequal(g$labels$text[g$labels$kind == "name"], c("x", "z"))
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(g)))
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(g) + ggplot2::scale_colour_viridis_c()))
  classed <- bandage_layout(
    gfa,
    data = list(nodes = data.frame(node = c("100000", "2", "3"), score = c(2, 10, 9))),
    nodes = list(encoding = list(color = list(field = "score", scale = list(type = "ordinal"))))
  )
  expect_no_error(ggplot2::ggplot_build(ggplot2::autoplot(classed)))
})

test_that("a drawing with no link draws, one node alone or a graph folded to its reference", {
  written <- function(...) {
    f <- tempfile(fileext = ".gfa")
    writeLines(c("H\tVN:Z:1.0", ...), f)
    f
  }
  alone <- written("S\ts1\t*\tLN:i:1000")
  on.exit(unlink(alone))
  segment <- function(name, bp, sequence, start, rank) {
    sprintf("S\t%s\t*\tLN:i:%d\tSN:Z:%s\tSO:i:%d\tSR:i:%d", name, bp, sequence, start, rank)
  }
  folded <- written(
    segment("s1", 50000L, "chr1", 0L, 0L), segment("s2", 50000L, "chr1", 50000L, 0L),
    segment("a", 300L, "HG1#1#c", 0L, 1L),
    "L\ts1\t+\ts2\t+\t0M", "L\ts1\t+\ta\t+\t0M", "L\ta\t+\ts2\t+\t0M"
  )
  on.exit(unlink(folded), add = TRUE)
  layouts <- list(
    bandage_layout(alone),
    bandage_layout(folded, transform = list(list(type = "fold", threshold = 10000)))
  )
  for (l in layouts) {
    expect_equal(nrow(l$edges), 0)
    expect_no_error(ggplot2::ggplotGrob(autoplot(l)))
    expect_no_error(ggplot2::ggplotGrob(ggplot2::ggplot(l) + geom_bandage_edges() + geom_bandage_nodes()))
  }
})

# A node the ramp paints is a stroke per colour, whose round ends overlap: a
# see-through ink darkened to a bead at each
test_that("a node or link with an alpha under 1 is stroked opaque in its colour mixed with the background, so overlaps keep one tone", {
  g <- bandage_layout(pggb)
  opacity <- function(col) grDevices::col2rgb(col, alpha = TRUE)["alpha", ]
  for (geom in list(geom_bandage_nodes, geom_bandage_edges)) {
    p <- ggplot2::ggplot(g) + geom(alpha = 0.4, background = "#202020")
    d <- ggplot2::layer_data(p)
    strokes <- ggplot2::layer_grob(p)[[1]]$children
    col <- unlist(lapply(strokes, function(x) if (inherits(x, "bandage_dots")) x$ink else x$gp$col), use.names = FALSE)
    expect_gt(length(col), 1)
    expect_true(all(opacity(col) == 255))
    first <- d[order(d$group), ]
    first <- first[!duplicated(first$group), ]
    expect_equal(col, ink(first$colour, 0.4, "#202020"))
  }
  expect_equal(drawn_ink(c("red", NA), c(1, 0.5), c(1, 1), "white"), c("#FF0000", NA))
})

test_that("walk rows drawn against another walk than `reference` names warn, on a GFA and on a walk file", {
  walks <- test_path("testdata", "ecoli_pggb.K12.walks.gz")
  region <- "K12#1#chr:1004500-1004961"
  expect_warning(
    r <- bandage_walk_rows(walks, region, reference = "NCTC86"),
    "reference = \"NCTC86\" is not the reference the graph is stored along: the rows are drawn against K12#1#chr",
    fixed = TRUE
  )
  expect_equal(r$reference, "K12#1#chr")
  expect_warning(bandage_walk_rows(walks, region, reference = "nope"), "names no walk in the graph: the rows are drawn against K12", fixed = TRUE)
  expect_warning(bandage_walk_rows(pggb, reference = "nope"), "names no walk in the graph: the rows are drawn against K12", fixed = TRUE)
  expect_no_warning(bandage_walk_rows(walks, region, reference = "K12"))
  expect_no_warning(r <- bandage_walk_rows(pggb, reference = "NCTC86"))
  expect_match(r$reference, "^NCTC86#1#chr")
})

test_that("an inversion's heads are open chevrons, six corners each, and a link's head is solid", {
  gfa <- tempfile(fileext = ".gfa")
  on.exit(unlink(gfa))
  segment <- function(name, bp, at) sprintf("S\t%s\t*\tLN:i:%d\tSN:Z:chr1\tSO:i:%d\tSR:i:0", name, bp, at)
  writeLines(c(
    segment("s1", 300000L, 0L), segment("s2", 250000L, 300000L),
    segment("s3", 250000L, 550000L), segment("s4", 300000L, 800000L),
    "S\tins\t*\tLN:i:200000\tSN:Z:alt\tSO:i:0\tSR:i:1",
    "L\ts1\t+\ts2\t+\t0M", "L\ts2\t+\ts3\t+\t0M", "L\ts3\t+\ts4\t+\t0M",
    "L\ts1\t+\ts3\t-\t0M", "L\ts2\t-\ts4\t+\t0M",
    "L\ts3\t+\tins\t+\t0M", "L\tins\t+\ts4\t+\t0M"
  ), gfa)
  # unasked, no link has a head but one that turns, and heads can be left out
  own <- bandage_layout(gfa, layout = "force")
  expect_gt(nrow(own$arrows), 0)
  expect_true(all(own$arrows$edge %in% own$edges$edge[own$edges$turn]))
  none <- list(arrows = list(show = FALSE))
  expect_equal(nrow(bandage_layout(gfa, layout = list(engine = "fmmm"), links = none)$arrows), 0)
  # the rail over an inversion of a level drawing keeps its own
  rail <- bandage_layout(gfa, layout = "force", links = none)
  expect_true(all(rail$arrows$edge %in% rail$edges$edge[rail$edges$turn]))
  g <- bandage_layout(gfa, layout = "ordered", links = list(arrows = list(every = TRUE)))
  turned <- g$arrows$edge %in% g$edges$edge[g$edges$turn]
  expect_gt(sum(turned), 1)
  expect_gt(sum(!turned), 0)
  expect_equal(is.na(g$arrows$chevronPx), !turned)
  d <- ggplot2::layer_data(ggplot2::ggplot(g) + geom_bandage_arrows())
  off <- head_outline(d)
  corners <- vapply(seq_len(nrow(d)), function(i) nrow(unique(cbind(off$dx[, i], off$dy[, i]))), 1)
  expect_equal(corners, ifelse(turned, 6, 4))
  # the first corner is the tip, and the arms reach as far behind it as `length`
  expect_equal(off$dx[1, ], rep(0, nrow(d)))
  expect_equal(sqrt(off$dx[2, ]^2 + off$dy[2, ]^2), sqrt(d$length^2 + d$halfwidth^2))
})
