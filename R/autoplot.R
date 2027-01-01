#' The graph as the Bandage view draws it
#'
#' The layout's spec, as core resolved it on the graph, drawn as ggplot2
#' layers: the node colour and width, and the link width where it shares the
#' nodes' scale, each with a field, become an `aes()` mapping of that field's
#' column and the `scale_*_bandage_*()` scale that paints it, over the domain
#' core measured, so `+` another scale redraws the graph in it and
#' [bandage_spec()] writes the plot back as a spec. Other channels keep
#' core's colours, opacities and widths through `I()`. Where `resolve.scale.color` keeps colours
#' independent, the default, a lifted walk's lanes take core's colours through
#' `I()`; where it is `shared` and every lifted walk takes one channel by
#' `progress` or `position`, the lanes map it with `aes()` too. Placeholders,
#' collapsed sites and runs through folded sites keep core's colours; under a
#' lift the lanes carry every colour and the rest fades in grey, so the node
#' colour is not mapped. The layout's pane is the panel, so a plot whose panel is
#' drawn at the spec's `width` by `height` draws the graph, its text and the
#' room bandage-core left for the text at one scale, as a browser's canvas
#' does. A row layout (`"anchored"`, `"samplerows"` or `"ordered"`) keeps its
#' rows the px apart core lays them, in the middle of the pane, so give it
#' the `height` its rows need. A bubble's halo, under
#' `bubbles = list(show = TRUE)`, lies under everything. Plain links lie under the nodes, and over them links that skip
#' reference sequence or turn strand against it, and plain links the nodes
#' would hide, their ends laid apart along them, so none is hidden under the
#' nodes it meets. Under a lift, what it fades is drawn first, as one layer
#' under the rest, mixed with the background after scales. Faceted by the
#' spec's `facet`, its `columns` across. The graph's key, as bandage-core
#' writes it, is at the top; an entry a scale stands for leaves it once `+`
#' replaces that scale, and the new scale's guide names it. The key wraps in the
#' width the plot is drawn in, so plots side by side in a patchwork or a grid
#' keep their keys apart. In a patchwork, a plot with a key fills its cell and
#' keeps its key where `guides = "collect"` gathers the others'; one without,
#' under `guides(bandage_keys = "none")`, lines its panel up with its
#' neighbours'.
#' @param object a `bandage_layout`
#' @param ... unused
#' @exportS3Method ggplot2::autoplot
autoplot.bandage_layout <- function(object, ...) {
  m <- object$meta
  faceted <- nrow(object$panels) > 1
  keyed <- !faceted && nrow(key_rows(object)) > 0
  genes <- if (nrow(object$genes)) geom_bandage_genes(key = NULL)
  enc <- encoded_channels(object)
  drawn <- function(lifted) {
    c(
      split_layer(geom_bandage_edges, enc$links, enc$lanes, over_nodes = FALSE, lifted = lifted),
      split_layer(geom_bandage_nodes, enc$nodes, enc$lanes, lifted = lifted),
      split_layer(geom_bandage_edges, enc$links, enc$lanes, over_nodes = TRUE, lifted = lifted),
      list(geom_bandage_arrows(lifted = lifted), geom_bandage_tips(lifted = lifted))
    )
  }
  p <- ggplot2::ggplot(object) + geom_bandage_halos() + drawn(FALSE) + drawn(TRUE) + genes[1:3] +
    geom_bandage_labels() + enc$scales
  if (faceted) {
    p <- p + geom_bandage_keys(text = FALSE) + facet_key_guide(object)
  } else if (keyed) {
    p <- p + key_guide(object)
  }
  p <- p +
    ggplot2::theme_void() +
    ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "white", colour = NA),
      plot.margin = ggplot2::margin(8, 8, 8, 8),
      legend.position = "bottom",
      legend.justification = "left",
      legend.margin = ggplot2::margin(l = 20),
      legend.title = ggplot2::element_text(size = 9, colour = "grey30"),
      legend.text = ggplot2::element_text(size = 9),
      strip.text = ggplot2::element_text(
        hjust = 0, lineheight = 1.1,
        margin = ggplot2::margin(b = 4 + (BAR_RISE + 2) * 72 / 96)
      ),
      panel.spacing = grid::unit(12, "pt")
    )
  if (keyed || faceted) {
    p <- p + ggplot2::theme(legend.location = "plot")
  }
  p <- p + ggplot2::coord_fixed(
    ratio = m$scaleY / m$scaleX, xlim = object$pane$x, ylim = object$pane$y,
    expand = FALSE, clip = "off"
  )
  if (faceted) {
    panels <- object$panels
    titles <- stats::setNames(
      paste0(
        panels$panel, panels$key,
        ifelse(nzchar(panels$range), paste0("\n", panels$range), "")
      ),
      panels$panel
    )
    p <- p + ggplot2::facet_wrap(
      ggplot2::vars(panel),
      ncol = m$spec$facet$columns,
      labeller = ggplot2::as_labeller(titles)
    )
  }
  if (m$referenceAxis) {
    p <- p +
      ggplot2::scale_x_continuous(
        name = m$referenceName,
        labels = function(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE)
      ) +
      ggplot2::theme(
        axis.text.x = ggplot2::element_text(size = 9, colour = "grey30"),
        axis.ticks.x = ggplot2::element_line(colour = "grey60"),
        axis.ticks.length.x = grid::unit(3, "pt"),
        axis.title.x = ggplot2::element_text(size = 10, margin = ggplot2::margin(t = 4)),
        axis.line.x = ggplot2::element_line(colour = "grey60")
      )
  }
  if (nrow(object$rows)) {
    p <- p +
      ggplot2::scale_y_continuous(
        name = NULL, breaks = object$rows$y, labels = object$rows$label
      ) +
      ggplot2::theme(
        axis.text.y = ggplot2::element_text(
          size = 9, colour = "grey20", hjust = 1, margin = ggplot2::margin(r = 6)
        )
      )
  }
  if (keyed) {
    class(p) <- c("bandage_plot", class(p))
  } else if (faceted) {
    class(p) <- c("bandage_faceted", class(p))
  }
  p
}

# A geom over the rows the spec's encoding paints, mapped as `mapping`, one
# over the lanes, mapped as `lanes`, and one over the rest, drawn in core's
# own inks; one over all where nothing is mapped
split_layer <- function(geom, mapping, lanes, ...) {
  c(
    if (length(mapping)) list(geom(mapping, encoded = TRUE, ...)),
    if (length(lanes)) list(geom(lanes, lanes = TRUE, ...)),
    list(geom(
      encoded = if (length(mapping)) FALSE,
      lanes = if (length(lanes)) FALSE, ...
    ))
  )
}

# The aesthetics the spec's channels map: a field each, the aes() of nodes,
# links and lanes, and the scale for each aesthetic. One scale serves an
# aesthetic, so links map their width only where it shares the nodes' scale,
# the node colour only where no lift gives the lanes every colour, and the
# lanes their colour only where resolve.scale.color shares it and every
# lifted walk takes the one channel
encoded_channels <- function(object) {
  spec <- object$meta$spec
  nodes <- spec$nodes$encoding
  links <- spec$links$encoding
  lift <- any(object$nodes$mark == "lane")
  sections <- object$graph_key$section
  same_scale <- function(a, b) {
    identical(lapply(a[order(names(a))], unlist), lapply(b[order(names(b))], unlist))
  }
  colour <- if (!lift) nodes$color
  width <- nodes$strokeWidth
  link_width <- links$strokeWidth
  mapped <- function(channel) !is.null(channel$field)
  link_shared <- mapped(link_width) && mapped(width) &&
    identical(link_width$field, width$field) && same_scale(link_width$scale, width$scale)
  node_aes <- Filter(Negate(is.null), list(
    colour = if (mapped(colour)) rlang::sym(colour$field),
    linewidth = if (mapped(width)) rlang::sym(width$field)
  ))
  link_aes <- if (link_shared) list(linewidth = rlang::sym(link_width$field))
  lane <- if (lift && identical(spec$resolve$scale$color, "shared")) shared_lane_channel(spec$walks)
  widths <- if (mapped(width)) {
    c(
      object$nodes[[width$field]][object$nodes$mark == "node"],
      if (link_shared) object$edges[[width$field]][object$edges$mark == "link"]
    )
  }
  width_explained <- "node-width" %in% sections || length(unique(stats::na.omit(widths))) < 2
  list(
    nodes = if (length(node_aes)) do.call(ggplot2::aes, node_aes),
    links = if (length(link_aes)) do.call(ggplot2::aes, link_aes),
    lanes = if (mapped(lane)) ggplot2::aes(colour = !!rlang::sym(lane$field)),
    scales = Filter(Negate(is.null), list(
      if (mapped(colour)) channel_scale("colour", colour, any(NODE_COLOUR_SECTIONS %in% sections)),
      if (mapped(lane)) channel_scale("colour", lane, TRUE),
      if (mapped(width)) channel_scale("linewidth", width, width_explained)
    ))
  )
}

# The one colour channel every lifted walk's lanes take by progress or
# position, NULL where they take more than one
shared_lane_channel <- function(walks) {
  channels <- unique(lapply(walks, function(w) w$encoding$color))
  one <- if (length(channels) == 1) channels[[1]]
  if (!is.null(one$field) && one$field %in% c("progress", "position")) one
}

NODE_COLOUR_SECTIONS <- c("ramp", "node-color")

#' @exportS3Method ggplot2::ggplot_build
ggplot_build.bandage_plot <- function(plot, ...) {
  model <- attr(plot$data, "bandage")
  dropped <- replaced_sections(plot)
  if (length(dropped) && !is.null(model)) {
    plot <- plot + key_guide(model, keys = key_rows(model, dropped))
  }
  built <- NextMethod()
  class(built) <- c("bandage_built", class(built))
  built
}

#' @exportS3Method ggplot2::ggplot_build
ggplot_build.bandage_faceted <- function(plot, ...) {
  model <- attr(plot$data, "bandage")
  dropped <- replaced_sections(plot)
  if (length(dropped) && !is.null(model)) {
    plot <- plot + facet_key_guide(model, dropped)
  }
  built <- NextMethod()
  class(built) <- c("bandage_faceted_built", class(built))
  built
}

# The sections of the graph's key that a scale `+` replaced stood for, which
# the new scale's guide names in their place
replaced_sections <- function(plot) {
  replaced <- function(aesthetic) {
    sc <- plot$scales$get_scales(aesthetic)
    !is.null(sc) && !isTRUE(sc$from_spec)
  }
  c(
    if (replaced("colour")) NODE_COLOUR_SECTIONS,
    if (replaced("linewidth")) c("node-width", "link-width"),
    if (replaced("alpha")) "opacity"
  )
}

#' @exportS3Method ggplot2::ggplot_gtable
ggplot_gtable.bandage_built <- function(data) keyed_table(pinned_top_left(NextMethod()), data)

#' @exportS3Method ggplot2::ggplot_gtable
ggplot_gtable.bandage_faceted_built <- function(data) keyed_table(NextMethod(), data)

# ggplot2 measures a guide as it makes the plot's table, against the whole page
# whatever cell the table is drawn in, so the table keeps what it takes to lay
# its key again in the width it is drawn in: the built plot, without the rows
# of its layers, which the guides do not read
keyed_table <- function(gt, built) {
  if (!length(key_boxes(gt))) {
    return(gt)
  }
  built$data <- lapply(built$data, function(d) d[0, , drop = FALSE])
  gt$bandage_key <- list(built = built, room = key_room())
  class(gt) <- c("bandage_table", class(gt))
  gt
}

# The rows of a table's layout that hold a box of guides over or under the panels
key_boxes <- function(gt) {
  drawn <- !vapply(gt$grobs, inherits, TRUE, "zeroGrob")
  which(gt$layout$name %in% c("guide-box-top", "guide-box-bottom") & drawn)
}

#' @exportS3Method grid::makeContext
makeContext.bandage_table <- function(x) {
  key <- x$bandage_key
  class(x) <- setdiff(class(x), "bandage_table")
  if (abs(key_room() - key$room) > 0.5) {
    fresh <- ggplot2::ggplot_gtable(key$built)
    for (i in key_boxes(x)) {
      at <- match(x$layout$name[i], fresh$layout$name)
      x$grobs[[i]] <- fresh$grobs[[at]]
      x$heights[x$layout$t[i]] <- fresh$heights[fresh$layout$t[at]]
    }
  }
  grid::makeContext(x)
}

# patchwork sizes every plot's margins before it knows how wide a column is, so
# a plot with a key goes in as one element filling its cell, which lays the key
# in the cell's width. The key is its own graph's, so it stays with the plot
# where patchwork collects guides. A plot without a key lines its panel up with
# its neighbours'
#' @exportS3Method patchwork::plot_table
plot_table.bandage_plot <- function(x, guides) {
  table <- ggplot2::ggplotGrob(x)
  if (inherits(table, "bandage_table")) {
    return(patchwork::patchGrob(patchwork::wrap_elements(full = table, clip = FALSE), guides))
  }
  class(x) <- setdiff(class(x), c("bandage_plot", "bandage_faceted"))
  NextMethod()
}

#' @exportS3Method patchwork::plot_table
plot_table.bandage_faceted <- plot_table.bandage_plot

pinned_top_left <- function(gt) {
  if (!isTRUE(gt$respect)) {
    return(gt)
  }
  panels <- gt$layout[startsWith(gt$layout$name, "panel"), ]
  around <- gt$layout$l < min(panels$l) & gt$layout$r > max(panels$r)
  gt <- gtable::gtable_add_cols(gt, grid::unit(1e-6, "null"), 1)
  gt <- gtable::gtable_add_cols(gt, grid::unit(1e-6, "null"), ncol(gt) - 1)
  gt <- gtable::gtable_add_rows(gt, grid::unit(1e-6, "null"), nrow(gt) - 1)
  gt$layout$l[around] <- pmin(gt$layout$l[around], 2)
  gt$layout$r[around] <- pmax(gt$layout$r[around], ncol(gt) - 1)
  respect <- matrix(0L, nrow(gt), ncol(gt))
  respect[cbind(panels$t, panels$l + 1)] <- 1L
  gt$respect <- respect
  gt
}

#' A walk lifted by pass, along its own length
#'
#' A bar for each walk a layout lifts with `color = list(field = "pass")`, in
#' the walk's own colour, each stretch on a node it steps again in the colour
#' of the pass it is on. Over the bar, a line over each of a pass's stretches,
#' a dotted hairline joining them, and the pass's name, with the bp it steps
#' again, over its longest stretch where it does not run into a name already
#' written along a bar as wide as the layout's `width`, as bandage-core's
#' figure draws it. Stack it under the layout's plot with patchwork, as
#' `autoplot(g) / bandage_pass_bar(g)`.
#' @param layout a `bandage_layout` that lifts a walk by pass
#' @return a ggplot
#' @export
bandage_pass_bar <- function(layout) {
  passes <- layout$passes
  if (!nrow(passes)) {
    stop(
      'the layout lifts no walk that steps a node again by pass; lift one as list(walk = , color = list(field = "pass"))',
      call. = FALSE
    )
  }
  walks <- unique(passes$walk)
  key <- layout$keys[match(walks, layout$keys$walk), ]
  bars <- layout$pass_bars[match(walks, layout$pass_bars$walk), ]
  bp <- bars$bp
  own <- all(bars$ownLengths)
  unit <- axis_unit(max(bp))
  at <- function(walk) length(walks) + 1 - match(walk, walks)
  bp_per_px <- max(bp) / (layout$meta$width - 2 * PASS_BAR_SIDE_PX)
  runs <- joined_runs(layout$pass_runs, bp_per_px)
  marks <- pass_marks(layout$pass_runs, passes, bp, walks, bp_per_px)
  half <- 0.18
  rise <- half + 0.12
  leg <- 0.08
  ggplot2::ggplot() +
    ggplot2::geom_rect(
      data = data.frame(y = at(walks), bp = bp, colour = key$stops),
      ggplot2::aes(xmin = 0, xmax = bp, ymin = y - half, ymax = y + half, fill = I(colour))
    ) +
    ggplot2::geom_rect(
      data = data.frame(runs, y = at(runs$walk)),
      ggplot2::aes(xmin = start, xmax = end, ymin = y - half, ymax = y + half, fill = I(color))
    ) +
    ggplot2::geom_segment(
      data = data.frame(marks$between, y = at(marks$between$walk) + rise + leg),
      ggplot2::aes(x = start, xend = end, y = y, yend = y, colour = I(color)),
      linewidth = px_linewidth(0.75), linetype = "12"
    ) +
    ggplot2::geom_path(
      data = data.frame(
        x = c(rbind(marks$own$start, marks$own$start, marks$own$end, marks$own$end)),
        y = rep(at(marks$own$walk), each = 4) + rise + c(0, leg, leg, 0),
        id = rep(seq_len(nrow(marks$own)), each = 4),
        colour = rep(marks$own$color, each = 4)
      ),
      ggplot2::aes(x = x, y = y, group = id, colour = I(colour)),
      linewidth = px_linewidth(1.5)
    ) +
    ggplot2::geom_text(
      data = data.frame(marks$names, y = at(marks$names$walk)),
      ggplot2::aes(x = x, y = y + rise + leg + 0.06, label = text, colour = I(color)),
      size = 3, fontface = "bold", vjust = 0
    ) +
    ggplot2::scale_x_continuous(
      if (own) {
        paste(unit$name, "along", if (length(walks) == 1) walks else "each walk")
      } else {
        paste(if (length(walks) == 1) walks else "each walk", "along its drawn route")
      },
      breaks = if (own) ggplot2::waiver() else NULL,
      labels = function(x) format(x / unit$bp, big.mark = ",", scientific = FALSE, trim = TRUE),
      expand = ggplot2::expansion(mult = 0.01)
    ) +
    ggplot2::scale_y_continuous(
      NULL,
      breaks = if (length(walks) > 1) at(walks) else NULL, labels = if (length(walks) > 1) walks else NULL,
      limits = c(1 - half - 0.05, length(walks) + rise + 0.45), expand = c(0, 0)
    ) +
    ggplot2::coord_cartesian(clip = "off") +
    ggplot2::theme_minimal(base_size = 10) +
    ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "white", colour = NA),
      panel.grid = ggplot2::element_blank(),
      axis.title.x = ggplot2::element_text(size = 9, colour = "grey30")
    )
}

# The bar runs the layout's width less this at each side, as bandage-core's
# does, which measures its names and joins in px along it
PASS_BAR_SIDE_PX <- 12
# a name's px a letter, in the bar's 11 px type
PASS_NAME_CHAR_PX <- 6.2

# Each pass's own stretches, those a hair apart as one; the gaps between
# them, dotted; and the pass's name over its longest stretch, kept inside the
# bar and left off where it would run into a name already placed, the passes
# in order
pass_marks <- function(runs, passes, bp, walks, bp_per_px) {
  own <- joined_runs(runs[order(match(runs$walk, walks), runs$pass, runs$start), ], bp_per_px)
  same <- own$walk[-1] == own$walk[-nrow(own)] & own$pass[-1] == own$pass[-nrow(own)]
  between <- data.frame(
    walk = own$walk[-1][same], color = own$color[-1][same],
    start = own$end[-nrow(own)][same], end = own$start[-1][same]
  )
  named <- data.frame(walk = character(), text = character(), color = character(), x = numeric(), half = numeric())
  for (i in seq_len(nrow(passes))) {
    mine <- own[own$walk == passes$walk[i] & own$pass == passes$pass[i], ]
    if (nrow(mine)) {
      longest <- which.max(mine$end - mine$start)
      half <- (nchar(passes$text[i]) * PASS_NAME_CHAR_PX / 2 + 2) * bp_per_px
      x <- min(max((mine$start[longest] + mine$end[longest]) / 2, half), bp[match(passes$walk[i], walks)] - half)
      placed <- named[named$walk == passes$walk[i], ]
      if (all(x + half <= placed$x - placed$half | x - half >= placed$x + placed$half)) {
        named[nrow(named) + 1, ] <- list(passes$walk[i], passes$text[i], passes$color[i], x, half)
      }
    }
  }
  list(own = own, between = between, names = named)
}

# Stretches of one walk and pass nearer than `gap` bp as one, so the hairline
# between two neighbouring nodes does not show the bar under them
joined_runs <- function(runs, gap) {
  parts <- c(
    TRUE,
    runs$walk[-1] != runs$walk[-nrow(runs)] | runs$pass[-1] != runs$pass[-nrow(runs)] |
      runs$start[-1] - runs$end[-nrow(runs)] >= gap
  )
  stretch <- cumsum(parts)
  first <- !duplicated(stretch)
  data.frame(
    walk = runs$walk[first], pass = runs$pass[first], color = runs$color[first],
    start = runs$start[first], end = as.vector(tapply(runs$end, stretch, max))
  )
}

# The unit an axis `span` bp long counts in
axis_unit <- function(span) {
  if (span < 2000) {
    list(name = "bp", bp = 1)
  } else if (span < 2e6) {
    list(name = "kb", bp = 1000)
  } else {
    list(name = "Mb", bp = 1e6)
  }
}
