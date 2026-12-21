# Values as JSON for the engine, a missing one as null
values_json <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (is.logical(x)) x <- as.numeric(x)
  V8::JS(jsonlite::toJSON(x, na = "null", digits = NA))
}

scale_json <- function(scale) {
  V8::JS(jsonlite::toJSON(scale, auto_unbox = TRUE, digits = NA, null = "null"))
}

# Each value through a colour scale of the graph grammar, as bandage-core
# paints it, in hex
core_colours <- function(scale, x) {
  if (!length(x)) {
    return(character())
  }
  as.character(unlist(engine()$call("bandage.scaledColors", scale_json(scale), values_json(x))))
}

# Each value through a width scale of the graph grammar, in px
core_widths <- function(scale, x) {
  if (!length(x)) {
    return(numeric())
  }
  as.numeric(unlist(engine()$call("bandage.scaledWidths", scale_json(scale), values_json(x))))
}

#' The colour schemes bandage-core paints with
#'
#' The names of core's schemes, read from the bundle: the node schemes
#' `rainbow`, `wheel`, `random`, `rank`, `depth` and `length`, and the walk
#' families `grey`, `blue`, `red`, `purple`, `green` and `orange`. Each has a
#' `scale_colour_bandage_*()` and a `scale_fill_bandage_*()`.
#' @return a character vector
#' @export
bandage_schemes <- function() {
  as.character(unlist(engine()$get("bandage.SCALE_INKS.schemes")))
}

# A continuous scale whose map hands each value to core's own scale, as
# stated in the grammar with the domain from the scale's limits, so a value
# is drawn in R as panbandage draws it. `core` is the grammar's scale less its
# domain; `paint` maps values through it
ScaleBandageContinuous <- ggplot2::ggproto("ScaleBandageContinuous", ggplot2::ScaleContinuous,
  core = list(),
  paint = function(scale, x) x,
  core_scale = function(self, limits = self$get_limits()) {
    scale <- self$core
    if (length(limits) == 2 && all(is.finite(limits))) {
      scale$domainMin <- limits[1]
      scale$domainMax <- limits[2]
    }
    scale
  },
  map = function(self, x, limits = self$get_limits()) {
    self$paint(self$core_scale(limits), x)
  }
)

# A scale of a nominal field core hashes to a colour, value by value, so a
# node keeps its colour in every cut
ScaleBandageDiscrete <- ggplot2::ggproto("ScaleBandageDiscrete", ggplot2::ScaleDiscrete,
  core = list(),
  core_scale = function(self, limits = self$get_limits()) self$core,
  # a column of numbers a spec classes takes each as a name
  transform = function(self, x) if (is.numeric(x)) plain_names(x) else x,
  map = function(self, x, limits = self$get_limits()) {
    core_colours(self$core, as.character(x))
  }
)

# The grammar's colour scale `core` as a ggplot2 scale of `aesthetics`
bandage_colour_scale <- function(aesthetics, core, name = ggplot2::waiver(),
                                 limits = NULL, na.value = NA, guide = NULL, ...) {
  if (!is.na(na.value)) core$invalid <- na.value
  core <- core[setdiff(names(core), c("domainMin", "domainMax"))]
  if (identical(core$type, "ordinal") || identical(core$scheme, "random")) {
    sc <- ggplot2::discrete_scale(
      aesthetics, palette = function(n) rep(NA_character_, n), name = name,
      limits = limits, guide = if (is.null(guide)) "legend" else guide,
      super = ScaleBandageDiscrete, ...
    )
  } else {
    sc <- ggplot2::continuous_scale(
      aesthetics, palette = function(x) core_colours(c(core, domainMin = 0, domainMax = 1), x),
      name = name, limits = limits, guide = if (is.null(guide)) "colourbar" else guide,
      super = ScaleBandageContinuous, ...
    )
    sc$paint <- core_colours
  }
  sc$core <- core
  sc
}

#' Colour scales in bandage-core's schemes
#'
#' A ggplot2 scale that paints each value as bandage-core does: the colour
#' comes from core's own scale in the bundle, over the scale's limits, so a
#' graph drawn in R takes the colours panbandage and JBrowse give it.
#' `scale_colour_bandage_*()` and `scale_fill_bandage_*()` name a scheme each,
#' as the graph spec's `scale.scheme` does: `rainbow`, the reference ramp red
#' to magenta that `position` takes; `wheel`, Bandage's whole hue circle that
#' `order` takes; `random`, a hue hashed from each value, stable across cuts,
#' for `node`; `rank`, rank 0 blue and then a gradient; `depth` and `length`,
#' a gradient each; and the walk families `grey`, `blue`, `red`, `purple`,
#' `green` and `orange`. [autoplot()][autoplot.bandage_layout] adds the one
#' the spec's node colour names, over the domain core measured, with no
#' guide, since the graph's key names the colour; [bandage_spec()]
#' writes it back as the channel's scale.
#' @param scheme one of [bandage_schemes()]
#' @param name the scale's title
#' @param limits the domain, `domainMin` and `domainMax`, the data's range
#'   when `NULL`
#' @param type `"linear"`, `"log"` or `"sqrt"`, how core spreads the scheme
#'   over the domain
#' @param na.value the colour of a missing value, the scale's `invalid`, core's
#'   grey when `NA`
#' @param guide a guide, a colourbar unless the scheme is `random`
#' @param aesthetics the aesthetics the scale serves
#' @param ... passed to [ggplot2::continuous_scale()], or
#'   [ggplot2::discrete_scale()] for `random`
#' @export
scale_colour_bandage <- function(scheme, name = ggplot2::waiver(), limits = NULL,
                                 type = c("linear", "log", "sqrt"), na.value = NA,
                                 guide = NULL, aesthetics = "colour", ...) {
  type <- match.arg(type)
  if (!scheme %in% bandage_schemes()) {
    stop(sprintf("no scheme %s: one of %s", scheme, paste(bandage_schemes(), collapse = ", ")), call. = FALSE)
  }
  core <- if (scheme == "random") list(type = "ordinal", scheme = scheme) else list(type = type, scheme = scheme)
  bandage_colour_scale(aesthetics, core, name, limits, na.value, guide, ...)
}

#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage <- function(scheme, ..., aesthetics = "fill") {
  scale_colour_bandage(scheme, ..., aesthetics = aesthetics)
}

#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_rainbow <- function(...) scale_colour_bandage("rainbow", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_wheel <- function(...) scale_colour_bandage("wheel", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_random <- function(...) scale_colour_bandage("random", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_rank <- function(...) scale_colour_bandage("rank", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_depth <- function(...) scale_colour_bandage("depth", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_length <- function(...) scale_colour_bandage("length", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_grey <- function(...) scale_colour_bandage("grey", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_blue <- function(...) scale_colour_bandage("blue", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_red <- function(...) scale_colour_bandage("red", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_purple <- function(...) scale_colour_bandage("purple", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_green <- function(...) scale_colour_bandage("green", ...)
#' @rdname scale_colour_bandage
#' @export
scale_colour_bandage_orange <- function(...) scale_colour_bandage("orange", ...)

#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_rainbow <- function(...) scale_fill_bandage("rainbow", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_wheel <- function(...) scale_fill_bandage("wheel", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_random <- function(...) scale_fill_bandage("random", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_rank <- function(...) scale_fill_bandage("rank", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_depth <- function(...) scale_fill_bandage("depth", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_length <- function(...) scale_fill_bandage("length", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_grey <- function(...) scale_fill_bandage("grey", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_blue <- function(...) scale_fill_bandage("blue", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_red <- function(...) scale_fill_bandage("red", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_purple <- function(...) scale_fill_bandage("purple", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_green <- function(...) scale_fill_bandage("green", ...)
#' @rdname scale_colour_bandage
#' @export
scale_fill_bandage_orange <- function(...) scale_fill_bandage("orange", ...)

#' Line widths as bandage-core draws them
#'
#' Each value's width in px from core's own width scale over the scale's
#' limits, drawn at px / `.pt`: proportional from zero, so the domain's top is
#' drawn at the range's top and nothing thinner than the range's bottom but a
#' zero, which is a hairline beneath it. A `"log"` width runs between the
#' range's ends. [autoplot()][autoplot.bandage_layout] adds the one the spec's
#' node width states, with a guide only where the graph's key has no
#' thickness entries; [bandage_spec()] writes it back as the channel's scale.
#' @inheritParams scale_colour_bandage
#' @param range the widths in px, 1/96 in, at the domain's ends
#' @param guide a guide, a legend by default
#' @export
scale_linewidth_bandage <- function(name = ggplot2::waiver(), range = c(1, 6),
                                    limits = NULL, type = c("linear", "log", "sqrt"),
                                    guide = "legend", ...) {
  bandage_width_scale(list(type = match.arg(type), range = as.list(range)), name, limits, guide, ...)
}

bandage_width_scale <- function(core, name = ggplot2::waiver(), limits = NULL,
                                guide = "legend", ...) {
  core <- core[setdiff(names(core), c("domainMin", "domainMax"))]
  sc <- ggplot2::continuous_scale(
    "linewidth",
    palette = function(x) px_linewidth(core_widths(c(core, domainMin = 0, domainMax = 1), x)),
    name = name, limits = limits, guide = guide,
    super = ScaleBandageContinuous, ...
  )
  sc$core <- core
  sc$paint <- function(scale, x) px_linewidth(core_widths(scale, x))
  sc
}

# The grammar's channel as the ggplot2 scale that draws it, over the domain
# the resolver measured, with a guide named by its field unless the graph's
# key names it
channel_scale <- function(aesthetic, channel, keyed) {
  scale <- channel$scale
  limits <- c(scale$domainMin, scale$domainMax)
  limits <- if (length(limits) == 2) unlist(limits)
  sc <- if (aesthetic == "linewidth") {
    bandage_width_scale(scale, channel$field, limits, guide = if (keyed) "none" else "legend")
  } else {
    bandage_colour_scale(aesthetic, scale, channel$field, limits, guide = if (keyed) "none")
  }
  sc$from_spec <- TRUE
  sc
}

position_scale <- function(scale, name, ...) {
  scale(
    name,
    ...,
    breaks = function(limits) seq(limits[1], limits[2], length.out = 3),
    labels = mb_labels,
    guide = ggplot2::guide_colourbar(
      order = 1, barwidth = grid::unit(120, "pt"), barheight = grid::unit(8, "pt"),
      title.position = "top", direction = "horizontal"
    )
  )
}

# Mb to as many decimals as tell the ends of the span apart
mb_labels <- function(x) {
  span <- diff(range(x, na.rm = TRUE)) / 1e6
  digits <- if (span > 0) max(2, ceiling(-log10(span)) + 1) else 2
  formatC(x / 1e6, format = "f", digits = digits)
}
