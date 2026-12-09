#' A plot written back as a graph spec
#'
#' The spec of the plot's layout, as [bandage_layout()] stated it, with what
#' the plot changes: a field mapped with `aes()` on [geom_bandage_nodes()] or
#' [geom_bandage_edges()] becomes the channel's `field`, `colour` the
#' `color`, `linewidth` the `strokeWidth` and `alpha` the `opacity`, and the
#' scale `+` gives that aesthetic becomes the channel's `scale`: a
#' `scale_*_bandage_*()` scale its scheme, type and limits; another
#' continuous scale its colours or widths at the ends as `range`, and its
#' limits as the domain; a discrete one its limits as an ordinal `domain` and
#' their colours as `range`. A colour mapped on the lanes, a layer of
#' `lanes = TRUE` as `autoplot()` draws where `resolve.scale.color` is
#' `shared`, becomes each lifted walk's `walks[].encoding.color`, a lane
#' field (`progress`, `position`, `pass`, ...) and the colour scale; lanes
#' drawn in core's colours through `I()` leave the walks' encodings as the
#' spec states them. A facet's `ncol` becomes the facet's `columns`.
#' What `autoplot()` drew from the spec and the plot leaves alone stays as the
#' spec states it. Core reads the result, so a field the grammar has no column
#' for is refused with the reason. The list is JSON-able as panbandage, JBrowse's
#' graph plugin and `bandage-figure` read it:
#' `jsonlite::toJSON(bandage_spec(p), auto_unbox = TRUE)`. A channel turned
#' off, the spec's `null`, is `NA` in the list, as [bandage_layout()] takes it.
#' @param plot a ggplot of a `bandage_layout`, as `autoplot()` or
#'   `ggplot(<bandage_layout>)` makes
#' @return the graph spec, a list
#' @export
bandage_spec <- function(plot) {
  model <- attr(plot$data, "bandage")
  if (is.null(model)) {
    stop("bandage_spec() writes a plot of a bandage_layout: autoplot(<bandage_layout>) or ggplot(<bandage_layout>)", call. = FALSE)
  }
  spec <- model$spec
  for (part in c("nodes", "links")) {
    encoding <- plot_encoding(plot, part, model$meta$spec[[part]]$encoding)
    if (length(encoding)) {
      stated <- if (is.null(spec[[part]]$encoding)) list() else spec[[part]]$encoding
      spec[[part]]$encoding <- utils::modifyList(stated, encoding)
    }
  }
  lanes <- lane_encoding(plot, model$meta$spec$walks)
  if (!is.null(lanes)) {
    spec$walks <- lapply(spec$walks, function(walk) {
      walk$encoding$color <- lanes
      walk
    })
  }
  if (inherits(plot$facet, "FacetWrap") && !is.null(plot$facet$params$ncol) && !is.null(spec$facet)) {
    spec$facet$columns <- plot$facet$params$ncol
  }
  json <- engine()$call("bandage.statedSpec", scale_json(spec))
  nulls_as_na(jsonlite::fromJSON(json, simplifyVector = FALSE))
}

# The spec's null, which turns a channel off, as the NA that R writes back as
# null, where a NULL in a list is written as {}
nulls_as_na <- function(x) {
  if (is.null(x)) NA else if (is.list(x)) lapply(x, nulls_as_na) else x
}

CHANNELS <- c(colour = "color", linewidth = "strokeWidth", alpha = "opacity")

# The channels the plot's layers of `part` state differently from the spec
# autoplot() drew, `resolved`: a field each layer maps, and the scale of its
# aesthetic unless it is the one autoplot() made for that field
plot_encoding <- function(plot, part, resolved) {
  geom <- if (part == "nodes") "GeomBandageNodes" else "GeomBandageEdges"
  fields <- mapped_fields(plot, part, names(CHANNELS), function(layer) {
    inherits(layer$geom, geom) && !isFALSE(layer$bandage_rows$encoded) && !isTRUE(layer$bandage_rows$lanes)
  })
  encoding <- list()
  for (aesthetic in names(fields)) {
    channel <- CHANNELS[[aesthetic]]
    field <- fields[[aesthetic]]
    sc <- plot$scales$get_scales(aesthetic)
    drawn <- isTRUE(sc$from_spec) && identical(field, resolved[[channel]]$field)
    if (!drawn) {
      scale <- if (!is.null(sc)) scale_spec(sc, aesthetic)
      encoding[[channel]] <- c(list(field = field), if (length(scale)) list(scale = scale))
    }
  }
  encoding
}

# The colour channel the plot's lane layers state differently from the one
# autoplot() drew from the resolved `walks`: the lane field they map and the
# colour scale, NULL where the lanes keep core's colours through I() or the
# plot leaves autoplot()'s mapping and scale alone
lane_encoding <- function(plot, walks) {
  field <- mapped_fields(plot, "lane", "colour", function(layer) {
    inherits(layer$geom, "GeomBandagePath") && isTRUE(layer$bandage_rows$lanes)
  })$colour
  sc <- plot$scales$get_scales("colour")
  drawn <- isTRUE(sc$from_spec) && identical(field, shared_lane_channel(walks)$field)
  if (!is.null(field) && !drawn) {
    scale <- if (!is.null(sc)) scale_spec(sc, "colour")
    c(list(field = field), if (length(scale)) list(scale = scale))
  }
}

# The field each aesthetic of `aesthetics` maps on the layers `picked` keeps,
# refused where two of them map it to different fields
mapped_fields <- function(plot, part, aesthetics, picked) {
  fields <- list()
  for (layer in Filter(picked, plot$layers)) {
    for (aesthetic in intersect(aesthetics, names(layer$mapping))) {
      field <- mapped_field(layer$mapping[[aesthetic]], aesthetic)
      if (!is.null(field)) {
        if (!is.null(fields[[aesthetic]]) && fields[[aesthetic]] != field) {
          stop(sprintf("the %s layers map %s to both %s and %s; a spec has one field a channel", part, aesthetic, fields[[aesthetic]], field), call. = FALSE)
        }
        fields[[aesthetic]] <- field
      }
    }
  }
  fields
}

# The field a mapping names, bare or through the .data pronoun; NULL for a
# constant, through I() or not; refused for an expression, which no column of
# the grammar's tables holds
mapped_field <- function(quo, aesthetic) {
  e <- rlang::quo_get_expr(rlang::as_quosure(quo))
  pronoun <- (rlang::is_call(e, "$", 2) || rlang::is_call(e, "[[", 2)) && identical(e[[2]], quote(.data))
  if (rlang::is_call(e, "I") || rlang::is_syntactic_literal(e)) {
    NULL
  } else if (is.symbol(e)) {
    as.character(e)
  } else if (pronoun && (is.symbol(e[[3]]) || rlang::is_string(e[[3]]))) {
    as.character(e[[3]])
  } else {
    stop(
      sprintf(
        "%s maps to `%s`, an expression; a spec's channel names a field, a column such as depth or position",
        aesthetic, rlang::expr_text(e)
      ),
      call. = FALSE
    )
  }
}

# A ggplot2 scale as the grammar's scale of a channel
scale_spec <- function(sc, aesthetic) {
  limits <- sc$limits
  stated_limits <- is.numeric(limits) && length(limits) == 2 && all(is.finite(limits))
  domain <- if (stated_limits && !isTRUE(sc$from_spec)) list(domainMin = limits[1], domainMax = limits[2])
  if (inherits(sc, c("ScaleBandageContinuous", "ScaleBandageDiscrete"))) {
    return(c(sc$core, domain))
  }
  type <- transform_type(sc)
  if (aesthetic == "linewidth") {
    c(list(type = type, range = as.list(sc$palette(c(0, 1)) * ggplot2::.pt)), domain)
  } else if (aesthetic == "alpha") {
    c(list(type = type, range = as.list(sc$palette(c(0, 1)))), domain)
  } else if (inherits(sc, "ScaleDiscrete")) {
    known <- is.character(limits) && length(limits) > 0
    c(
      list(type = "ordinal"),
      if (known) list(domain = as.list(limits), range = as.list(opaque_hex(sc$palette(length(limits)))))
    )
  } else {
    c(list(type = type, range = as.list(opaque_hex(sc$palette(seq(0, 1, length.out = 9))))), domain)
  }
}

transform_type <- function(sc) {
  name <- if (is.function(sc$get_transformation)) sc$get_transformation()$name else "identity"
  if (grepl("^log", name)) "log" else if (name == "sqrt") "sqrt" else "linear"
}

opaque_hex <- function(colours) {
  grDevices::rgb(t(grDevices::col2rgb(unname(colours))), maxColorValue = 255)
}
