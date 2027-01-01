# The core states widths in css px, 1/96 in, which is also R's lwd unit
px_linewidth <- function(px) px / ggplot2::.pt

px <- function(v) grid::unit(v / 96, "inches")

width_px <- function(u) grid::convertWidth(u, "inches", valueOnly = TRUE) * 96

#' @exportS3Method ggplot2::fortify
fortify.bandage_layout <- function(model, data, ...) {
  model$drawn <- new.env(parent = emptyenv())
  structure(nodes_of(model), bandage = model)
}

layout_of <- function(data) {
  model <- attr(data, "bandage")
  if (is.null(model)) {
    stop("a bandage geom needs ggplot(<bandage_layout>) or data = <bandage_layout>")
  }
  model
}

# what a layer draws from: its own `data`, or the plot's bandage_layout
table_from <- function(data, pick) {
  if (inherits(data, "bandage_layout")) {
    return(pick(data))
  }
  if (is.null(data)) {
    return(function(plot_data) pick(layout_of(plot_data)))
  }
  data
}

with_defaults <- function(mapping, defaults) {
  defaults[names(mapping)] <- mapping
  defaults
}

# bandage-core paints what a lift fades opaque into one layer under the rest
# and lays that layer down once at its alpha, so where faded strokes overlap
# they do not darken. Over the background alone that is each faded stroke
# drawn opaque in its colour mixed with the background, the faded layer first
ink <- function(color, alpha, background) {
  bg <- as.vector(grDevices::col2rgb(background)) / 255
  mixed <- bg + (grDevices::col2rgb(color) / 255 - bg) * rep(alpha, each = 3)
  grDevices::rgb(t(mixed))
}

# The ink a geom strokes a row in once scales have mapped its colour, mixed
# with the background at its alpha times its `fade`, so a colour or alpha
# mapped with aes() fades as core's own. A node the ramp paints is a stroke per
# colour, whose round ends overlap: a see-through ink drew a dark bead at each.
drawn_ink <- function(colour, alpha, fade, background) {
  alpha[is.na(alpha)] <- 1
  opacity <- alpha * fade
  mixed <- opacity < 1 & !is.na(colour)
  out <- ggplot2::alpha(colour, alpha)
  out[mixed] <- ink(colour[mixed], opacity[mixed], background)
  out
}

# Faded strokes go under lifted ones, as the canvas paints them. A stroke's
# index repeats in every panel, and one may be faded in one panel and lifted
# in the next.
in_draw_order <- function(d, id) {
  key <- paste(as.integer(d$panel), d[[id]])
  d$draw <- match(key, unique(key[order(d$lifted, d[[id]])]))
  d[order(d$draw), ]
}

nodes_of <- function(model) {
  once(model, "nodes", in_draw_order(slid_back(model$nodes, model$meta, "x", "y"), "stroke"))
}

edges_of <- function(model) {
  once(model, "edges", {
    e <- slid_back(model$edges, model$meta, c("x0", "cx0"), c("y0", "cy0"))
    e <- slid_back(e, model$meta, c("cx1", "x1"), c("cy1", "y1"), end = "1")
    e <- bezier_points(e, model$meta$scaleX)
    in_draw_order(e, "curve")
  })
}

# A plot's layers each ask for the nodes or the edges as drawn, a dozen times
# over in autoplot(), so a plot's layout keeps each table once it is made, in
# the `drawn` environment fortify() gives it
once <- function(model, table, made) {
  kept <- model$drawn
  if (!is.environment(kept)) {
    return(made)
  }
  if (is.null(kept[[table]])) kept[[table]] <- made
  kept[[table]]
}

# The rows a layer draws: those a lift fades (`lifted = FALSE`) or the rest
# (`TRUE`), those the spec's encoding paints (`encoded = TRUE`) or those
# drawn in core's own inks (`FALSE`), and a lifted walk's lanes (`lanes =
# TRUE`) or the rest (`FALSE`); NULL keeps all
rows_in <- function(d, lifted, encoded, encodes, lanes = NULL) {
  keep <- rep(TRUE, nrow(d))
  if (!is.null(lifted)) keep <- keep & d$lifted == lifted
  if (!is.null(encoded)) keep <- keep & encodes(d) == encoded
  if (!is.null(lanes)) keep <- keep & (d$mark == "lane") == lanes
  d[keep, ]
}

# slid_back takes a lane's px offset off its data coordinates and
# GeomBandagePath adds it back in px, so lanes keep their spacing at any size
slid_back <- function(d, meta, x, y, end = "") {
  offset <- d[[paste0("offset", end)]]
  slide_x <- d[[paste0("nx", end)]] * offset
  slide_y <- d[[paste0("ny", end)]] * offset
  for (col in x) d[[col]] <- d[[col]] - slide_x / meta$scaleX
  for (col in y) d[[col]] <- d[[col]] - slide_y / meta$scaleY
  d[[paste0("slide_x", end)]] <- slide_x
  d[[paste0("slide_y", end)]] <- slide_y
  d
}

# A curve gets a point every few px of its control polygon at the fit scale,
# so the many short links draw as two points and a long loop stays smooth
bezier_points <- function(e, scale) {
  reach <- abs(e$cx0 - e$x0) + abs(e$cy0 - e$y0) + abs(e$cx1 - e$cx0) +
    abs(e$cy1 - e$cy0) + abs(e$x1 - e$cx1) + abs(e$y1 - e$cy1)
  steps <- pmin(32, pmax(2, ceiling(reach * scale / 3)))
  i <- rep(seq_len(nrow(e)), steps)
  t <- (sequence(steps) - 1) / (steps[i] - 1)
  u <- 1 - t
  b0 <- u^3
  b1 <- 3 * u^2 * t
  b2 <- 3 * u * t^2
  b3 <- t^3
  out <- e[i, setdiff(names(e), c("x0", "y0", "cx0", "cy0", "cx1", "cy1", "x1", "y1"))]
  out$x <- b0 * e$x0[i] + b1 * e$cx0[i] + b2 * e$cx1[i] + b3 * e$x1[i]
  out$y <- b0 * e$y0[i] + b1 * e$cy0[i] + b2 * e$cy1[i] + b3 * e$y1[i]
  out$slide_x <- (b0 + b1) * e$slide_x[i] + (b2 + b3) * e$slide_x1[i]
  out$slide_y <- (b0 + b1) * e$slide_y[i] + (b2 + b3) * e$slide_y1[i]
  out
}

# A path per group, each one colour and width, as one polyline grob in group
# order. GeomPath asks every group whether it is constant, which over the
# tens of thousands of strokes in a graph is most of the drawing time.
GeomBandagePath <- ggplot2::ggproto("GeomBandagePath", ggplot2::Geom,
  required_aes = c("x", "y"),
  default_aes = ggplot2::aes(
    colour = "grey30", linewidth = 1, alpha = NA, linetype = 1,
    slide_x = 0, slide_y = 0, fade = 1, dotted = FALSE
  ),
  draw_key = ggplot2::draw_key_path,
  draw_panel = function(data, panel_params, coord, background = "white") {
    if (!nrow(data)) {
      return(grid::nullGrob())
    }
    d <- coord$transform(data[order(data$group), ], panel_params)
    first <- d[!duplicated(d$group), ]
    # solid and dotted strokes alternate in the order they lie over each other
    run <- cumsum(c(TRUE, diff(first$dotted) != 0))
    grid::gTree(children = do.call(grid::gList, lapply(split(seq_len(nrow(first)), run), function(at) {
      rows <- d[d$group %in% first$group[at], ]
      look <- first[at, ]
      x <- grid::unit(rows$x, "native") + px(rows$slide_x)
      y <- grid::unit(rows$y, "native") + px(rows$slide_y)
      col <- drawn_ink(look$colour, look$alpha, look$fade, background)
      lwd <- look$linewidth * ggplot2::.pt
      if (look$dotted[1]) {
        dots_grob(x, y, match(rows$group, look$group), lwd, col)
      } else {
        grid::polylineGrob(
          x, y,
          id = rows$group,
          gp = grid::gpar(
            col = col, lwd = lwd, lty = look$linetype,
            lineend = "round", linejoin = "round"
          )
        )
      }
    })))
  }
)

skip_dot_gap <- function() engine()$get("bandage.SKIP_DOT_GAP_PX")

# Lines as round dots, as bandage-core draws a skip: line `id[i]` has dots
# `width[id]` px wide, one on each of its ends and the rest evenly between, as
# near `gap` px from edge to edge as that leaves. They are laid out when the
# panel is drawn, since their spacing is in px whatever its scale
dots_grob <- function(x, y, id, width, ink, gap = skip_dot_gap()) {
  grid::gTree(x = x, y = y, id = id, width = width, ink = ink, gap = gap, cl = "bandage_dots")
}

#' @exportS3Method grid::makeContent
makeContent.bandage_dots <- function(x) {
  across <- grid::convertX(x$x, "inches", valueOnly = TRUE) * 96
  up <- grid::convertY(x$y, "inches", valueOnly = TRUE) * 96
  lines <- lapply(split(seq_along(x$id), x$id), function(at) {
    id <- x$id[at[1]]
    data.frame(dots_along(across[at], up[at], x$width[id] + x$gap), id = id)
  })
  dots <- do.call(rbind, lines)
  grid::setChildren(x, grid::gList(grid::circleGrob(
    px(dots$x), px(dots$y), px(x$width[dots$id] / 2),
    gp = grid::gpar(col = NA, fill = x$ink[dots$id])
  )))
}

# Points from one end of a line to the other, evenly apart, near `step`
dots_along <- function(x, y, step) {
  along <- c(0, cumsum(sqrt(diff(x)^2 + diff(y)^2)))
  long <- along[length(along)]
  if (long == 0) {
    return(list(x = x[1], y = y[1]))
  }
  at <- seq(0, long, length.out = max(1, round(long / step)) + 1)
  turns <- !duplicated(along)
  list(
    x = stats::approx(along[turns], x[turns], at, rule = 2)$y,
    y = stats::approx(along[turns], y[turns], at, rule = 2)$y
  )
}

GeomBandageNodes <- ggplot2::ggproto("GeomBandageNodes", GeomBandagePath)
GeomBandageEdges <- ggplot2::ggproto("GeomBandageEdges", GeomBandagePath)

#' Graph nodes as thick paths
#'
#' By default each node takes the colour, opacity and width bandage-core gives
#' it, through `I()`. Map `colour`, `alpha` or `linewidth` to a field of the
#' node table, a column named as the graph spec names it (`node`, `order`,
#' `depth`, `haplotypes`, `length`, `rank`, `position`, `frequency`), and give
#' a scale, such as [scale_colour_bandage_rainbow()] or
#' [scale_linewidth_bandage()], to draw it your own way; [bandage_spec()]
#' writes the mapping back as the spec's `nodes.encoding`. `depth` counts the
#' passes the walks make through the node, and `haplotypes` the haplotypes
#' that pass it, each once however often it passes. `frequency` is the share
#' of the graph's haplotypes that pass the node, `haplotypes` over all of
#' them, never above 1, or the node's `AF` tag or its entry in `frequencies`
#' as given, and `NA` with none of the three. `position` is the
#' reference bp at the node's middle, or at the middle of the piece of it a
#' stroke draws where the position ramp paints it in pieces, and `NA` off the
#' reference. A row a lift fades, or whose `alpha` is under 1, is drawn opaque
#' in its colour mixed with `background` after scales map it, so a mapped colour
#' fades too and strokes that overlap do not darken. It hides what is under it.
#' @param mapping aesthetics that override the defaults
#' @param data a `bandage_layout`, or `NULL` for the plot's
#' @param background what faded and see-through ink is mixed with, the plot's
#'   background
#' @param lifted `FALSE` for only the rows a lift fades, which the Bandage view
#'   paints as one layer under everything else, `TRUE` for only the rest,
#'   `NULL` for all
#' @param encoded `TRUE` for only the strokes the spec's node encoding paints,
#'   `FALSE` for only those drawn in core's own inks: a lifted walk's lanes, a
#'   placeholder for sequence not read, a collapsed site's band, a path's
#'   stripe and a run through folded sites, `NULL` for all. The `mark` column
#'   names which each row is
#' @param lanes `TRUE` for only a lifted walk's lanes, whose `walk`, `lane`,
#'   `pass`, `slot`, `progress` and `position` columns a lane's colour maps,
#'   `FALSE` for only the rest, `NULL` for all
#' @param ... passed to [ggplot2::layer()] params
#' @export
geom_bandage_nodes <- function(mapping = NULL, data = NULL, background = "white",
                               lifted = NULL, encoded = NULL, lanes = NULL, ...) {
  path_layer(
    GeomBandageNodes, mapping, data,
    function(m) rows_in(nodes_of(m), lifted, encoded, function(d) d$mark == "node", lanes),
    background, list(lifted = lifted, encoded = encoded, lanes = lanes), ...
  )
}

#' Graph edges as their Bezier curves
#'
#' A link that skips reference sequence, an arch of round dots or short, or that
#' reads one reference node as the reference does and the next against it, is
#' the only mark of what it joins, and a plain link whose ends the layout lays
#' apart along the nodes would be hidden under them, so draw these over the
#' nodes they meet: plain links with `over_nodes = FALSE` before
#' [geom_bandage_nodes()], and these with `over_nodes = TRUE` after it, as
#' [autoplot()][autoplot.bandage_layout] and the Bandage view do. Map
#' `colour`, `alpha` or `linewidth` to a link field, `from`, `to`, `depth`,
#' `haplotypes` or `skipped`, to draw the links your own way.
#' @inheritParams geom_bandage_nodes
#' @param over_nodes `TRUE` for only the links the Bandage view paints over the
#'   nodes, those whose rows have `deletion`, `turn` or `along`, `FALSE` for
#'   only the rest, `NULL` for all
#' @param encoded `TRUE` for only the links the spec's link encoding paints,
#'   `FALSE` for only those drawn in core's own inks: a lifted walk's lanes,
#'   the deletions and the links of a run through folded sites, `NULL` for
#'   all. The `mark` column names which each row is
#' @export
geom_bandage_edges <- function(mapping = NULL, data = NULL,
                               background = "white", over_nodes = NULL,
                               lifted = NULL, encoded = NULL, lanes = NULL, ...) {
  path_layer(GeomBandageEdges, mapping, data, function(m) {
    e <- rows_in(edges_of(m), lifted, encoded, function(d) d$mark == "link", lanes)
    if (is.null(over_nodes)) e else e[with(e, deletion | turn | along) == over_nodes, ]
  }, background, list(lifted = lifted, encoded = encoded, lanes = lanes, over_nodes = over_nodes), ...)
}

# ggplot2 keys a layer under any legend whose aesthetic it maps, I() or not,
# so the default inks would stroke solid over every key's own swatch. The
# layer keeps which rows it draws as `bandage_rows`
path_layer <- function(geom, mapping, data, pick, background, rows, ...) {
  mapping <- with_defaults(mapping, ggplot2::aes(
    x = x, y = y, group = draw, slide_x = slide_x, slide_y = slide_y,
    colour = I(color), linewidth = I(px_linewidth(width)), alpha = I(alpha),
    fade = fade, dotted = dotted
  ))
  asis <- vapply(mapping, function(q) rlang::is_call(rlang::quo_get_expr(rlang::as_quosure(q)), "I"), TRUE)
  l <- ggplot2::layer(
    geom = geom, stat = "identity", position = "identity",
    data = table_from(data, pick),
    mapping = mapping,
    inherit.aes = FALSE, show.legend = ifelse(asis, FALSE, NA),
    params = list(background = background, ...)
  )
  l$bandage_rows <- rows
  l
}

GeomBandageArrow <- ggplot2::ggproto("GeomBandageArrow", ggplot2::Geom,
  required_aes = c("x", "y", "angle", "length", "halfwidth"),
  default_aes = ggplot2::aes(fill = "grey30", alpha = 1, halo = FALSE, fade = 1, chevron = NA),
  draw_key = ggplot2::draw_key_polygon,
  draw_panel = function(data, panel_params, coord, background = "white") {
    if (!nrow(data)) {
      return(grid::nullGrob())
    }
    d <- coord$transform(data, panel_params)
    off <- head_outline(d)
    heads <- function(rows, gp) {
      grid::polygonGrob(
        x = grid::unit(rep(d$x[rows], each = 6), "native") + px(as.vector(off$dx[, rows])),
        y = grid::unit(rep(d$y[rows], each = 6), "native") + px(as.vector(off$dy[, rows])),
        id = rep(seq_along(rows), each = 6),
        gp = gp
      )
    }
    haloed <- which(d$halo)
    grid::gTree(children = do.call(grid::gList, c(
      if (length(haloed)) {
        list(heads(haloed, grid::gpar(col = "white", fill = NA, lwd = 2 * HEAD_HALO_PX, linejoin = "round")))
      },
      list(heads(seq_len(nrow(d)), grid::gpar(col = NA, fill = drawn_ink(d$fill, d$alpha, d$fade, background))))
    )))
  }
)

# px of white each side of a head's outline, under a head wider than its lane
HEAD_HALO_PX <- 1.5

GeomBandageTip <- ggplot2::ggproto("GeomBandageTip", ggplot2::Geom,
  required_aes = c("x", "y", "angle", "back", "side", "width"),
  default_aes = ggplot2::aes(colour = "grey30", alpha = 1, fade = 1),
  draw_key = ggplot2::draw_key_path,
  draw_panel = function(data, panel_params, coord, background = "white") {
    if (!nrow(data)) {
      return(grid::nullGrob())
    }
    d <- coord$transform(data, panel_params)
    off <- tip_outline(d)
    grid::polylineGrob(
      x = grid::unit(rep(d$x, each = 3), "native") + px(as.vector(off$dx)),
      y = grid::unit(rep(d$y, each = 3), "native") + px(as.vector(off$dy)),
      id = rep(seq_len(nrow(d)), each = 3),
      gp = grid::gpar(
        col = drawn_ink(d$colour, d$alpha, d$fade, background), lwd = px_linewidth(d$width) * ggplot2::.pt,
        lineend = "round", linejoin = "round"
      )
    )
  }
)

# Each tip's arm, apex and other arm, a column each, in px off the apex
tip_outline <- function(d) {
  ux <- cos(d$angle)
  uy <- sin(d$angle)
  list(
    dx = rbind(-ux * d$back - uy * d$side, 0, -ux * d$back + uy * d$side),
    dy = rbind(-uy * d$back + ux * d$side, 0, -uy * d$back - ux * d$side)
  )
}

#' Tips at the ends of lines that continue outside the region
#'
#' A small open arrow tip in the line's colour, its apex on the line's tip,
#' drawn where the loaded data shows the line's sequence goes on: a haplotype
#' that leaves or rejoins the reference outside the region, or the reference
#' itself. A faded tip is stroked opaque in its colour mixed with the
#' background, as the faded nodes are. `ends = list(show = FALSE)` in
#' [bandage_layout()] leaves the layout's `tips` table empty.
#' @inheritParams geom_bandage_nodes
#' @export
geom_bandage_tips <- function(mapping = NULL, data = NULL,
                              background = "white", lifted = NULL, ...) {
  ggplot2::layer(
    geom = GeomBandageTip, stat = "identity", position = "identity",
    data = table_from(data, function(m) rows_in(m$tips, lifted, NULL)),
    mapping = with_defaults(mapping, ggplot2::aes(
      x = x, y = y, angle = angle, back = back, side = side, width = width,
      colour = I(color), alpha = I(alpha), fade = fade
    )),
    inherit.aes = FALSE, show.legend = FALSE,
    params = list(background = background, ...)
  )
}

# Each head's outline from its tip round, a column each, in px off the tip. An
# inversion's open chevron, its arms `chevron` px thick, has six corners. A
# solid head has four: its tip, left barb, notch and right barb, the notch
# given three times so every column is as long
head_outline <- function(d) {
  ux <- cos(d$angle)
  uy <- sin(d$angle)
  open <- !is.na(d$chevron)
  # how far behind the tip the inside of a chevron's angle lies
  inside <- ifelse(open, d$chevron * sqrt(d$length^2 + d$halfwidth^2) / d$halfwidth, d$length * 0.75)
  barb <- ifelse(open, d$length + inside, inside)
  half <- ifelse(open, d$halfwidth, 0)
  back <- rbind(0, d$length, barb, inside, barb, d$length)
  side <- rbind(0, d$halfwidth, half, 0, -half, -d$halfwidth)
  across <- function(u) rep(u, each = 6)
  list(
    dx = -across(ux) * back - across(uy) * side,
    dy = -across(uy) * back + across(ux) * side
  )
}

# css px of text as ggplot2's size, in mm
px_size <- function(px) px * 72 / 96 / ggplot2::.pt

SIZE_INK <- "#18181c"
GENE_INK <- "#1c1c22"

# The labels of `kinds` the core placed, the leaders drawn first; `pick`
# gives the table a column the label's mapping reads
placed_labels <- function(data, kinds, ink, params, mapping = ggplot2::aes(),
                          pick = function(m, l) l) {
  labels <- function(m) pick(m, m$labels[m$labels$kind %in% kinds, ])
  list(
    ggplot2::layer(
      geom = ggplot2::GeomSegment, stat = "identity", position = "identity",
      data = table_from(data, function(m) {
        l <- labels(m)
        l[!is.na(l$x1), ]
      }),
      mapping = ggplot2::aes(x = x1, y = y1, xend = x2, yend = y2),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(colour = ink, alpha = 0.6, linewidth = px_linewidth(0.8))
    ),
    ggplot2::layer(
      geom = ggplot2::GeomLabel, stat = "identity", position = "identity",
      data = table_from(data, labels),
      mapping = with_defaults(mapping, ggplot2::aes(x = x, y = y, label = text, size = I(px_size(size)))),
      inherit.aes = FALSE, show.legend = FALSE,
      params = c(list(label.padding = grid::unit(1.5, "pt"), label.r = grid::unit(2, "pt")), params)
    )
  )
}

#' Node lengths, node names and pass names, where the Bandage view writes them
#'
#' Each placeholder's length, the bp of a stretch the cut did not read, and
#' every node's where node lengths are on (`nodeLengths` when the layout is
#' made, else bandage-core's default), on a pale backing at the place the Bandage view gives it, with a leader to its loop
#' where the label stands off. Where the layout states
#' `labels = list(nodes = list(field = ))`, each node's value of that field,
#' such as a name from the `nodes` table, in bold on a white backing at the
#' middle of the node, a quarter of the way along it, or beside it on a leader
#' where other labels hold every spot along it. Where the layout states
#' `labels = list(loops = list(field = ))`, each loop writes the names of the
#' walks taking it before its length, along it or beside it on a leader, in
#' the colour the loop is drawn in where a node table column or the walks give
#' it one. A walk lifted by pass has each
#' pass named in
#' the pass's colour beside one of its threads, with a leader in that colour
#' to a dot on the thread. Under `bubbles = list(show = TRUE)` each bubble's
#' name stands over its nodes on a white chip ringed in the halos' colour, and
#' a bubble under 50 bp, which has no halo, has a tick over it.
#' [autoplot()][autoplot.bandage_layout] adds it.
#' @inheritParams geom_bandage_nodes
#' @return the bubbles' ticks and names, the node names' leaders and the
#'   names, the leaders and the labels of the lengths, the leaders and the
#'   names beside loops, then the leaders, the dots and the names of the
#'   passes, eleven layers
#' @export
geom_bandage_labels <- function(data = NULL) {
  c(
    bubble_labels(data),
    node_names(data),
    placed_labels(
      data, c("placeholder", "length"), SIZE_INK,
      list(fill = ggplot2::alpha("white", 0.8), border.colour = NA),
      mapping = ggplot2::aes(colour = I(ink)),
      pick = function(m, l) inked_labels(l)
    ),
    loop_labels(data),
    pass_labels(data)
  )
}

#' Bubble halos, where the Bandage view draws them
#'
#' Under `bubbles = list(show = TRUE)`, a wide pale stroke along every node
#' inside each bubble, the nodes between the two the bubble hangs from, which
#' [geom_bandage_labels()] names. bandage-core lays its halos over the graph
#' at an opacity of 0.22, which tints the nodes under them; this draws them in
#' that colour mixed with `background`, so add it before the nodes and links,
#' as [autoplot()][autoplot.bandage_layout] does, and they keep their own
#' colours. A bubble under 50 bp has a tick in place of a halo, and a bubble
#' that is the whole drawing has neither.
#' @inheritParams geom_bandage_nodes
#' @export
geom_bandage_halos <- function(data = NULL, background = "white") {
  ggplot2::layer(
    geom = ggplot2::GeomPath, stat = "identity", position = "identity",
    data = table_from(data, function(m) {
      h <- m$halos
      style <- m$meta$halo
      h$ink <- rep(if (nrow(h)) ink(style$color, style$alpha, background) else "", nrow(h))
      h$px <- rep(if (nrow(h)) style$width else 0, nrow(h))
      h
    }),
    mapping = ggplot2::aes(x = x, y = y, group = stroke, colour = I(ink), linewidth = I(px_linewidth(px))),
    inherit.aes = FALSE, show.legend = FALSE,
    params = list(lineend = "round", linejoin = "round")
  )
}

# A small bubble's tick, a round-ended bar standing on its foot, and each
# bubble's name in the halos' colour on a white chip ringed in it
bubble_labels <- function(data) {
  list(
    ggplot2::layer(
      geom = ggplot2::GeomSegment, stat = "identity", position = "identity",
      data = table_from(data, function(m) {
        t <- m$halo_ticks
        style <- m$meta$halo
        n <- nrow(t)
        half <- if (n) style$tickWidth / 2 / m$meta$scaleY else 0
        t$y0 <- t$y + half
        t$y1 <- t$y + rep(if (n) style$tickHeight / m$meta$scaleY else 0, n) - half
        t$ink <- rep(if (n) style$color else "", n)
        t$px <- rep(if (n) style$tickWidth else 0, n)
        t
      }),
      mapping = ggplot2::aes(x = x, y = y0, xend = x, yend = y1, colour = I(ink), linewidth = I(px_linewidth(px))),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(lineend = "round")
    ),
    ggplot2::layer(
      geom = ggplot2::GeomLabel, stat = "identity", position = "identity",
      data = table_from(data, function(m) m$labels[m$labels$kind == "bubble", ]),
      mapping = ggplot2::aes(x = x, y = y, label = text, size = I(px_size(size)), colour = I(color)),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(
        label.padding = grid::unit(1.5, "pt"), label.r = grid::unit(2, "pt"),
        fill = ggplot2::alpha("white", 0.85)
      )
    )
  )
}

# Each label with the colour it is written in: the one its loop is drawn in
# where it names the loop's walks, else the lengths' ink
inked_labels <- function(l) {
  l$ink <- ifelse(is.na(l$color) | l$color == "", SIZE_INK, l$color)
  l
}

# A loop's names beside it, where none fit along it: a leader in the loop's
# colour from the names to the loop's middle, and the names in that colour
loop_labels <- function(data) {
  loops <- table_from(data, function(m) inked_labels(m$labels[m$labels$kind == "loop", ]))
  list(
    ggplot2::layer(
      geom = ggplot2::GeomSegment, stat = "identity", position = "identity",
      data = table_from(data, function(m) {
        l <- inked_labels(m$labels[m$labels$kind == "loop", ])
        l[!is.na(l$x1), ]
      }),
      mapping = ggplot2::aes(x = x1, y = y1, xend = x2, yend = y2, colour = I(ink)),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(linewidth = px_linewidth(0.8))
    ),
    ggplot2::layer(
      geom = ggplot2::GeomLabel, stat = "identity", position = "identity",
      data = loops,
      mapping = ggplot2::aes(x = x, y = y, label = text, size = I(px_size(size)), colour = I(ink)),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(
        label.padding = grid::unit(1.5, "pt"), label.r = grid::unit(2, "pt"),
        fill = ggplot2::alpha("white", 0.85), border.colour = NA
      )
    )
  )
}

# Each node's name in bold on a white backing on its node, or beside it on a
# leader
node_names <- function(data) {
  names <- function(m) m$labels[m$labels$kind == "name", ]
  list(
    ggplot2::layer(
      geom = ggplot2::GeomSegment, stat = "identity", position = "identity",
      data = table_from(data, function(m) {
        l <- names(m)
        l[!is.na(l$x1), ]
      }),
      mapping = ggplot2::aes(x = x1, y = y1, xend = x2, yend = y2),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(colour = SIZE_INK, alpha = 0.6, linewidth = px_linewidth(0.8))
    ),
    ggplot2::layer(
      geom = ggplot2::GeomLabel, stat = "identity", position = "identity",
      data = table_from(data, names),
      mapping = ggplot2::aes(x = x, y = y, label = text, size = I(px_size(size))),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(
        colour = SIZE_INK, fill = ggplot2::alpha("white", 0.85), border.colour = NA,
        fontface = "bold", label.padding = grid::unit(1.5, "pt"), label.r = grid::unit(2, "pt")
      )
    )
  )
}

# A pass's name as bandage-core's figure writes it: a leader in the pass's
# colour from the name to a dot on the pass's thread, and the name in that
# colour on a white chip ringed in it
pass_labels <- function(data) {
  passes <- table_from(data, function(m) m$labels[m$labels$kind == "pass", ])
  list(
    ggplot2::layer(
      geom = ggplot2::GeomSegment, stat = "identity", position = "identity",
      data = passes,
      mapping = ggplot2::aes(x = x1, y = y1, xend = x2, yend = y2, colour = I(color)),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(linewidth = px_linewidth(1))
    ),
    ggplot2::layer(
      geom = ggplot2::GeomPoint, stat = "identity", position = "identity",
      data = passes,
      mapping = ggplot2::aes(x = x2, y = y2, colour = I(color)),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(size = PASS_DOT_PX / ggplot2::.pt, stroke = 0, shape = 16)
    ),
    ggplot2::layer(
      geom = ggplot2::GeomLabel, stat = "identity", position = "identity",
      data = passes,
      mapping = ggplot2::aes(x = x, y = y, label = text, size = I(px_size(size)), colour = I(color)),
      inherit.aes = FALSE, show.legend = FALSE,
      params = list(
        label.padding = grid::unit(1.5, "pt"), label.r = grid::unit(2, "pt"),
        fill = ggplot2::alpha("white", 0.9), fontface = "bold"
      )
    )
  )
}

# a filled circle of pch 16 is as wide in px as its fontsize in pt, which
# ggplot2 takes as size times .pt
PASS_DOT_PX <- 4

# The exon gold, the core's own where the caller gives no colour
inked <- function(colour) {
  function(m, table) {
    table$ink <- rep(if (is.null(colour)) m$meta$inks$exon else colour, nrow(table))
    table
  }
}

# Each exon's stretch in each panel, outlined `line` px wide round the `inner`
# px bandage-core gives it to clear
exons_of <- function(model, line) {
  e <- model$exons
  e$width <- e$inner + 2 * line
  e
}

#' Genes pinned on the backbone
#'
#' Outlines each exon with a box round the stretch of node that carries it,
#' clear of the node's ink and of the lifted lanes on it, as bandage-core
#' outlines it, on the nodes the drawing strokes, and names each gene where the
#' Bandage view places its name, with a leader to its pin, on a pale backing
#' with no frame, so gold marks exons alone. Needs a layout made
#' with `genes`; add it after [geom_bandage_nodes()], since the ring is drawn
#' over what lies under it. Each ring clears the widths bandage-core draws, so
#' a node a mapped `linewidth` draws wider can reach past it. A gene whose row
#' is dropped from the layout's `genes` goes unnamed, and one dropped from its
#' `exons` unoutlined.
#' @inheritParams geom_bandage_nodes
#' @param outline px width of the outline's line, bandage-core's when `NULL`;
#'   0 draws none
#' @param colour the outline's colour, the Bandage view's exon gold when `NULL`
#' @param key the legend entry naming the outline, or `NULL` for none
#' @return the outlines, the names' leaders and the names, and the outline's
#'   legend entry
#' @export
geom_bandage_genes <- function(data = NULL, outline = NULL, colour = NULL,
                               key = "exon") {
  ink <- inked(colour)
  line <- if (is.null(outline)) core_exon_line() else outline
  c(
    list(ggplot2::layer(
      geom = GeomBandageExons, stat = "identity", position = "identity",
      data = table_from(data, function(m) ink(m, exons_of(m, line))),
      mapping = ggplot2::aes(x = x, y = y, group = interaction(panel, stretch), width = width, colour = I(ink)),
      params = list(line = line),
      inherit.aes = FALSE, show.legend = FALSE
    )),
    placed_labels(
      data, "gene", GENE_INK,
      list(
        text.colour = GENE_INK, fill = ggplot2::alpha("white", 0.85), border.colour = NA,
        fontface = "italic"
      ),
      pick = function(m, labels) labels[labels$item %in% m$genes$gene, ]
    ),
    if (!is.null(key)) {
      list(ggplot2::guides(bandage_genes = exon_key(if (is.null(colour)) core_exon() else colour, key)))
    }
  )
}

core_exon <- function() engine()$get("bandage.EXON_COLOR")

core_exon_line <- function() engine()$get("bandage.EXON_LINE_PX")

GeomBandageExons <- ggplot2::ggproto("GeomBandageExons", ggplot2::Geom,
  required_aes = c("x", "y", "width"),
  default_aes = ggplot2::aes(colour = "#daa520"),
  draw_key = ggplot2::draw_key_path,
  draw_panel = function(data, panel_params, coord, line) {
    if (!nrow(data) || line <= 0) {
      return(grid::nullGrob())
    }
    d <- coord$transform(data[order(data$group), ], panel_params)
    grid::gTree(d = d, line = line, cl = "bandage_exon_rings")
  }
)

# The outlines as bandage-core's exonOutlineTree draws them, boxes flat at their
# ends: every stretch's outer band, its inner width and the line each side and
# past each end, less every stretch's inner band, so outlines that touch join
# into one and none crosses the ink inside. The bands are cut in inches when the panel is drawn, since a band's
# width is in px whatever the panel's scale
#' @exportS3Method grid::makeContent
makeContent.bandage_exon_rings <- function(x) {
  d <- x$d
  d$x <- grid::convertX(grid::unit(d$x, "npc"), "inches", valueOnly = TRUE)
  d$y <- grid::convertY(grid::unit(d$y, "npc"), "inches", valueOnly = TRUE)
  paths <- lapply(split(d, d$group), function(s) list(x = s$x, y = s$y))
  width <- vapply(split(d$width, d$group), `[`, 0, 1)
  band <- function(paths, width) {
    lines <- lapply(split(seq_along(paths), width), function(i) {
      polyclip::polylineoffset(
        unname(paths[i]), width[i[1]] / 2 / 96,
        jointype = "round", endtype = "openbutt", arctol = width[i[1]] / 2 / 96 / ROUND_STEPS
      )
    })
    polyclip::polysimplify(unlist(unname(lines), recursive = FALSE), filltype = "nonzero")
  }
  ring <- polyclip::polyclip(
    band(lapply(paths, run_on, by = x$line / 96), width), band(paths, width - 2 * x$line),
    op = "minus"
  )
  grid::setChildren(x, grid::gList(if (length(ring)) {
    grid::pathGrob(
      unlist(lapply(ring, `[[`, "x")), unlist(lapply(ring, `[[`, "y")),
      id = rep(seq_along(ring), lengths(lapply(ring, `[[`, "x"))),
      rule = "evenodd", default.units = "inches",
      gp = grid::gpar(fill = d$colour[1], col = NA)
    )
  }))
}

# polyclip's arcs deviate from a true circle by at most radius / ROUND_STEPS,
# so a bend reads as a curve in a zoomed PDF, as the SVG figure's does
ROUND_STEPS <- 2000

# A line with each end run on `by` the way it was going
run_on <- function(line, by) {
  n <- length(line$x)
  ends <- function(v) {
    far <- function(i, j) {
      long <- sqrt((line$x[i] - line$x[j])^2 + (line$y[i] - line$y[j])^2)
      if (long == 0) 0 else (v[i] - v[j]) / long * by
    }
    c(v[1] + far(1, 2), v[-c(1, n)], v[n] + far(n, n - 1))
  }
  list(x = ends(line$x), y = ends(line$y))
}

exon_key <- function(colour, label) {
  text <- grid::textGrob(
    label,
    x = px(23), just = "left", gp = grid::gpar(fontsize = 9, col = "grey15")
  )
  outline <- grid::rectGrob(
    x = px(1), width = px(16), height = px(10), just = "left",
    gp = grid::gpar(col = colour, fill = NA, lwd = px_linewidth(2) * ggplot2::.pt, linejoin = "mitre")
  )
  ggplot2::guide_custom(
    grid::grobTree(outline, text),
    width = px(23) + grid::grobWidth(text), height = px(14), order = 9
  )
}

# The graph's key as bandage-core's graphKey states it, an entry a row, each
# thickness group's entries after its name, less the exon outline's where the
# layout's exons have been dropped
key_rows <- function(model, dropped = character()) {
  k <- model$graph_key
  k <- k[(k$section != "exon" | nrow(model$exons) > 0) & !k$section %in% dropped, ]
  paths <- path_entries(model$path_key)
  if (!nrow(k)) {
    return(paths)
  }
  rows <- data.frame(
    strong = k$strong, text = k$text, under = k$under, swatch = k$swatch,
    colour = k$color, alpha = k$alpha, stops = k$stops, solid = k$solid,
    px = as.numeric(k$px), from_px = as.numeric(k$fromPx), motif = motifs_of(model$graph_key_marks, k$key),
    motif_px = as.numeric(k$motifWidth), rim = k$rim, rim_px = as.numeric(k$rimPx),
    stringsAsFactors = FALSE
  )
  headed <- which(k$group %in% c("Thickness", "Node thickness", "Link thickness") & !duplicated(k$group))
  heads <- if (length(headed)) key_entry(strong = k$group[headed]) else empty_key()
  out <- rbind(rows, heads)
  rbind(out[order(c(seq_len(nrow(rows)), headed - 0.5)), ], paths)
}

# A swatch and a name for each path `paths.show` stripes, after the graph's
# own entries, as bandage-figure's key lists them
path_entries <- function(paths) {
  if (!NROW(paths)) {
    return(empty_key())
  }
  entries <- key_entry(text = paths$path, swatch = "swatch")
  entries$colour <- paths$color
  entries
}

# Entries of the key's columns, a swatch's colours where it has any
key_entry <- function(strong = "", text = "", swatch = "", stops = "") {
  data.frame(
    strong = strong, text = text, under = "", swatch = swatch, colour = "", alpha = 1,
    stops = stops, solid = "", px = NA_real_, from_px = NA_real_,
    motif = I(rep(list(NULL), max(lengths(list(strong, text, swatch, stops))))),
    motif_px = NA_real_,
    rim = "", rim_px = NA_real_
  )
}

empty_key <- function() {
  data.frame(
    strong = character(), text = character(), under = character(), swatch = character(),
    colour = character(), alpha = numeric(), stops = character(), solid = character(),
    px = numeric(), from_px = numeric(),
    motif = I(list()), motif_px = numeric(), rim = character(), rim_px = numeric()
  )
}

# Each lifted walk's bar, faceted one a panel, with its name and note
walk_bars <- function(model) {
  k <- model$keys
  if (!nrow(k)) {
    return(cbind(empty_key(), panel = character()))
  }
  shades <- grepl(",", k$stops, fixed = TRUE)
  data.frame(
    strong = k$walk, text = k$note, under = k$scale, swatch = ifelse(shades, "scale", "swatch"),
    colour = ifelse(shades, "", k$stops), alpha = 1, stops = ifelse(shades, k$stops, ""),
    solid = "", px = NA_real_, from_px = NA_real_, motif = I(rep(list(NULL), nrow(k))), motif_px = NA_real_,
    rim = "", rim_px = NA_real_,
    panel = factor(k$panel, levels = model$panels$panel)
  )
}

keys_of <- function(model) {
  if (nrow(model$panels) > 1) walk_bars(model) else key_rows(model)
}

GeomBandageKey <- ggplot2::ggproto("GeomBandageKey", ggplot2::Geom,
  required_aes = c("swatch", "text"),
  default_aes = ggplot2::aes(
    strong = "", under = "", ink = "", alpha = 1, stops = "", solid = "", px = NA, from_px = NA,
    motif = list(NULL), motif_px = NA, rim = "", rim_px = NA
  ),
  extra_params = c("na.rm", "text"),
  draw_panel = function(data, panel_params, coord, text = TRUE) {
    if (!nrow(data)) {
      return(grid::nullGrob())
    }
    names(data)[names(data) == "ink"] <- "colour"
    grid::gTree(keys = data, text = text, top = if (text) 6 else -BAR_RISE, cl = "bandage_keys")
  }
)

# px a panel's unlabelled bar stands above the panel's top edge, under the
# panel's title and off the drawing
BAR_RISE <- 14

#' @exportS3Method grid::makeContent
makeContent.bandage_keys <- function(x) {
  top <- if (is.null(x$top)) 6 else x$top
  grid::setChildren(x, key_grobs(x$keys, x$text, width_px(grid::unit(1, "npc")), top)$grobs)
}

key_font <- grid::gpar(fontsize = 8.25, col = "grey15")
key_bold <- grid::gpar(fontsize = 8.25, col = "grey15", fontface = "bold")

# px a swatch takes along the line: a scale's or a thickness's bar or wedge, a motif
# as wide as core draws it, a mark's square, or nothing for a note
swatch_px <- function(swatch, motif_px = NA_real_) {
  ifelse(
    swatch %in% c("scale", "width", "wedge"), 48,
    ifelse(!is.na(motif_px), pmax(18, motif_px), ifelse(nzchar(swatch), 18, 0))
  )
}

# Each entry's motif, its nodes and strokes as core's keyMotif draws them and
# figureData lists them in graph_key_marks, a row a point; none for the rest
motifs_of <- function(marks, keys) {
  I(lapply(keys, function(key) if (key %in% marks$key) marks[marks$key == key, ]))
}

# A motif's parts at `at` px along the line whose middle is `mid`: a node's
# corners filled, a stroke's points joined by lines or as one Bezier curve, in
# round dots where core states a dash
motif_grob <- function(motif, at, mid) {
  grid::gTree(children = do.call(grid::gList, lapply(split(motif, motif$part), function(p) {
    x <- px(at + p$x)
    y <- mid - px(p$y)
    ink <- ggplot2::alpha(p$color[1], p$alpha[1])
    if (p$shape[1] == "fill") {
      grid::polygonGrob(x, y, gp = grid::gpar(col = NA, fill = ink))
    } else {
      lwd <- p$lineWidth[1]
      if (nzchar(p$dash[1])) {
        line <- if (p$shape[1] == "curve") curve_points(p$x, p$y) else p
        step <- as.numeric(strsplit(p$dash[1], " ", fixed = TRUE)[[1]][2])
        return(dots_grob(
          px(at + line$x), mid - px(line$y), rep(1, length(line$x)), lwd, ink,
          gap = step - lwd
        ))
      }
      round <- isTRUE(p$round[1])
      gp <- grid::gpar(
        col = ink, lwd = lwd, lty = "solid",
        lineend = if (round) "round" else "butt", linejoin = if (round) "round" else "mitre"
      )
      if (p$shape[1] == "curve") grid::bezierGrob(x, y, gp = gp) else grid::linesGrob(x, y, gp = gp)
    }
  })))
}

# Points along the one Bezier curve of four points
curve_points <- function(x, y) {
  t <- seq(0, 1, length.out = 33)
  b <- cbind((1 - t)^3, 3 * (1 - t)^2 * t, 3 * (1 - t) * t^2, t^3)
  list(x = as.vector(b %*% x), y = as.vector(b %*% y))
}

# One entry's swatch at `at` px along the line whose middle is `mid`: its motif
# where core gives one, whatever its kind, else the mark drawn here for its
# kind. A kind with neither is an error, since the entry would name a blank
swatch_grob <- function(k, at, mid) {
  if (!is.null(k$motif[[1]])) {
    return(motif_grob(k$motif[[1]], at, mid))
  }
  ink <- function(colour = k$colour, alpha = k$alpha) ggplot2::alpha(colour, alpha)
  lwd <- function(px) px_linewidth(px) * ggplot2::.pt
  x <- function(px) px(at + px)
  switch(k$swatch,
    scale = grid::rectGrob(
      x(0), mid, px(48), px(8), just = "left",
      gp = grid::gpar(col = NA, fill = grid::linearGradient(
        strsplit(k$stops, ",", fixed = TRUE)[[1]], x1 = 0, y1 = 0.5, x2 = 1, y2 = 0.5
      ))
    ),
    swatch = grid::rectGrob(x(0), mid, px(18), px(8), just = "left", gp = grid::gpar(col = NA, fill = ink())),
    chip = grid::rectGrob(x(4), mid, px(10), px(10), just = "left", gp = grid::gpar(col = NA, fill = ink())),
    # half in each ink where the bar keys a band's pale stretch after its solid one
    width = {
      inks <- c(if (nzchar(k$solid)) k$solid, k$colour)
      long <- 48 / length(inks)
      grid::rectGrob(
        x(long * (seq_along(inks) - 1)), mid, px(long), px(k$px), just = "left",
        gp = grid::gpar(col = NA, fill = ink(inks))
      )
    },
    wedge = {
      base <- mid - px(max(k$px, k$from_px) / 2)
      grid::polygonGrob(
        grid::unit.c(x(0), x(48), x(48), x(0)),
        grid::unit.c(base, base, base + px(k$px), base + px(k$from_px)),
        gp = grid::gpar(col = NA, fill = ink())
      )
    },
    hollow = grid::roundrectGrob(
      x(1), mid, px(16), px(8), just = "left", r = grid::unit(0.5, "snpc"),
      gp = grid::gpar(col = k$rim, fill = ink(), lwd = lwd(k$rim_px))
    ),
    line = grid::segmentsGrob(x(5), mid, x(13), mid, gp = grid::gpar(col = ink(), lwd = lwd(1.5), lineend = "butt")),
    outline = grid::rectGrob(
      x(1), mid, px(16), px(10), just = "left",
      gp = grid::gpar(col = ink(), fill = NA, lwd = lwd(2), linejoin = "mitre")
    ),
    halo = grid::segmentsGrob(x(5), mid, x(13), mid, gp = grid::gpar(col = ink(alpha = 0.35), lwd = lwd(8), lineend = "round")),
    threads = grid::segmentsGrob(
      x(0), mid + px(c(3, 0, -3)), x(18), mid + px(c(3, 0, -3)),
      gp = grid::gpar(col = ink(), lwd = lwd(1.5), lineend = "butt")
    ),
    heads = grid::segmentsGrob(
      x(0), mid, x(c(9, 18)), mid,
      arrow = grid::arrow(angle = 25, length = px(5), type = "closed"),
      gp = grid::gpar(col = ink(), fill = ink(), lwd = lwd(1.5), lineend = "butt", linejoin = "mitre")
    ),
    # marks on the pane's edges have words alone
    overrun = NULL,
    stop("the key has no mark for a `", k$swatch, "` entry", call. = FALSE)
  )
}

# One entry's words as grobs, and the px it takes along its line
entry_words <- function(k, text) {
  said <- function(words, font) if (text && nzchar(words)) grid::textGrob(words, just = "left", gp = font)
  wide_of <- function(g) if (is.null(g)) 0 else width_px(grid::grobWidth(g))
  bar <- swatch_px(k$swatch, k$motif_px)
  e <- list(
    bar = bar, gap = if (bar > 0) 5 else 0,
    strong = said(k$strong, key_bold), words = said(k$text, key_font), under = said(k$under, key_font)
  )
  e$strong_px <- wide_of(e$strong)
  spoken <- e$strong_px + wide_of(e$words)
  e$wide <- max(bar + if (spoken > 0) e$gap + spoken else 0, wide_of(e$under))
  e$heads <- bar == 0 && !is.null(e$strong) && is.null(e$words)
  e
}

# The entries laid along lines across `room` px from `top` px under the
# viewport's top edge, a new line where the next would run past it, or where
# a group's name would end a line with its first entry on the next; a line
# holding a stretch under an entry is two tall
key_grobs <- function(data, text, room, top = 6) {
  entries <- lapply(seq_len(nrow(data)), function(i) entry_words(data[i, ], text))
  grobs <- list()
  at <- 6
  tall <- 16
  for (i in seq_along(entries)) {
    e <- entries[[i]]
    led <- if (e$heads && i < length(entries)) 16 + entries[[i + 1]]$wide else 0
    if (at > 6 && at + e$wide + led > room) {
      at <- 6
      top <- top + tall + 4
      tall <- 16
    }
    mid <- grid::unit(1, "npc") - px(top + 4)
    placed <- list(
      if (e$bar > 0) swatch_grob(data[i, ], at, mid),
      if (!is.null(e$strong)) grid::editGrob(e$strong, x = px(at + e$bar + e$gap), y = mid),
      if (!is.null(e$words)) grid::editGrob(e$words, x = px(at + e$bar + e$gap + e$strong_px), y = mid),
      if (!is.null(e$under)) grid::editGrob(e$under, x = px(at), y = mid - px(16))
    )
    grobs <- c(grobs, Filter(Negate(is.null), placed))
    if (!is.null(e$under)) tall <- 32
    at <- at + e$wide + 16
  }
  list(grobs = do.call(grid::gList, grobs), height = top + tall)
}

KEY_INSET <- (8 + 8 + 20) * 96 / 72

key_guide <- function(model, position = "top", keys = key_rows(model)) {
  ggplot2::guides(bandage_keys = ggplot2::guide_custom(
    grid::gTree(keys = keys, text = TRUE, cl = c("bandage_key_guide", "bandage_keys")),
    position = position
  ))
}

# Faceted, each panel's bar goes unlabelled under its title, so a key below
# the panels names the shading, then the graph's key: what the panels fade
# and the skips
facet_key_guide <- function(model, dropped = character()) {
  keys <- rbind(shade_entries(model), key_rows(model, dropped))
  if (nrow(keys)) key_guide(model, "bottom", keys)
}

# What the panels' ramps run over, an entry a field: with the ramp where every
# panel shaded by the field has the one, and in words alone where they differ
shade_entries <- function(model) {
  shaded <- model$keys[grepl(",", model$keys$stops, fixed = TRUE), ]
  reference <- if (is.null(model$meta$referenceName)) "the reference" else model$meta$referenceName
  do.call(rbind, lapply(unique(shaded$field), function(field) {
    ramps <- unique(shaded$stops[shaded$field == field])
    one <- length(ramps) == 1
    over <- if (field == "position") {
      paste("position on", reference)
    } else if (is.null(model$spec$data$region)) {
      "each walk, start to end"
    } else {
      "each walk, across the region"
    }
    key_entry(
      text = if (one) over else paste0("each panel's bar: ", over),
      swatch = if (one) "scale" else "", stops = if (one) ramps else ""
    )
  }))
}

key_room <- function() {
  max(60, width_px(grid::unit(1, "npc")) - KEY_INSET)
}

#' @exportS3Method grid::widthDetails
widthDetails.bandage_key_guide <- function(x) px(key_room())

#' @exportS3Method grid::heightDetails
heightDetails.bandage_key_guide <- function(x) {
  px(6 + key_grobs(x$keys, TRUE, key_room())$height)
}

#' Each lifted walk's colour bar, as the Bandage view's key draws it
#'
#' A bar of the walk's colour, or of the scale a shaded walk runs over, with
#' its name and what it leaves out, at the top left of the panel; unfaceted,
#' the rest of the graph's key follows. A skip's row draws its arch alone,
#' as the drawing paints it, `skips part of K12 chr`, and a
#' line end's row its tip leaving a node,
#' `continues outside the region`, each as bandage-core draws it, from the
#' layout's `graph_key_marks`.
#' @inheritParams geom_bandage_nodes
#' @param text write each entry's words beside its bar; faceted, the panel's
#'   title already does. A bar without its words stands just above the panel,
#'   clear of the drawing, so it needs a coord with `clip = "off"` and room
#'   under the panel's title, as [autoplot()][autoplot.bandage_layout] gives it
#' @export
geom_bandage_keys <- function(data = NULL, text = TRUE) {
  ggplot2::layer(
    geom = GeomBandageKey, stat = "identity", position = "identity",
    data = table_from(data, keys_of),
    mapping = ggplot2::aes(
      swatch = swatch, text = text, strong = strong, under = under, ink = colour,
      alpha = I(alpha), stops = stops, solid = solid, px = px, from_px = from_px, motif = motif, motif_px = motif_px, rim = rim, rim_px = rim_px
    ),
    inherit.aes = FALSE, show.legend = FALSE,
    params = list(text = text)
  )
}

#' Strand arrowheads, a fixed size at any zoom
#'
#' A head wider than its lane stands on a white halo, as the Bandage view
#' draws it, where the layout's `arrows` table marks it `halo`. A faded head is
#' filled opaque in its colour mixed with the background, as the faded nodes
#' and links are.
#' @inheritParams geom_bandage_nodes
#' @export
geom_bandage_arrows <- function(mapping = NULL, data = NULL,
                                background = "white", lifted = NULL, ...) {
  ggplot2::layer(
    geom = GeomBandageArrow, stat = "identity", position = "identity",
    data = table_from(data, function(m) rows_in(m$arrows, lifted, NULL)),
    mapping = with_defaults(mapping, ggplot2::aes(
      x = x, y = y, angle = angle, length = length, halfwidth = halfWidth, chevron = chevronPx,
      fill = I(color), alpha = I(alpha), halo = halo, fade = fade
    )),
    inherit.aes = FALSE, show.legend = FALSE,
    params = list(background = background, ...)
  )
}
