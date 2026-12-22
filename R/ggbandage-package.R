#' @keywords internal
#' @importFrom ggplot2 autoplot fortify
#' @importFrom utils globalVariables
"_PACKAGE"

utils::globalVariables(c(
  "x", "y", "draw", "ink", "width", "angle", "halfWidth", "chevronPx",
  "color", "alpha", "panel", "name", "stretch", "gene", "stops", "walk",
  "note", "xmin", "xmax", "kind", "label", "id", "position",
  "letter", "block", "key", "colour", "slide_x", "slide_y",
  "strong", "text", "under", "swatch", "px", "from_px", "motif", "motif_px", "rim", "rim_px",
  "size", "x1", "y1", "x2", "y2", "fill", "start", "end", "halo",
  "deletion", "turn", "along", "xend", "yend", "fade", "back", "side", "short",
  "at", "class", "stroke", "y0"
))

#' @export
ggplot2::autoplot
