#' @keywords internal
#' @importFrom ggplot2 autoplot fortify
#' @importFrom utils globalVariables
"_PACKAGE"

utils::globalVariables(c(
  "x", "y", "draw", "ink", "width", "angle", "halfWidth", "chevronPx",
  "color", "alpha", "panel", "stretch", "stops", "solid", "id", "colour", "slide_x",
  "slide_y", "strong", "text", "under", "swatch", "px", "from_px", "motif",
  "motif_px", "rim", "rim_px", "size", "x1", "y1", "x2", "y2", "start",
  "end", "halo", "deletion", "turn", "along", "fade", "back", "side",
  "stroke", "y0", "dotted"
))

#' @export
ggplot2::autoplot
