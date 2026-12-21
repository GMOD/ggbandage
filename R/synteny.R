#' Each walk as a row of blocks, joined where adjacent rows share a node
#'
#' Synteny rows: every walk on one bp scale from its own first base, a row of
#' block arrows each pointing the way the walk reads it, coloured by the gene
#' it helps build. Grey ribbons join sequence on the same graph node in
#' adjacent rows: straight where the rows hold it at the same place, slanted
#' where it sits further along one of them, and twisted where they read it in
#' opposite directions. Unlike [bandage_walk_rows()], no row is a reference:
#' each is measured along itself, which suits a set of circles or other
#' molecules that share blocks in many orders.
#' @inheritParams bandage_layout
#' @param walks the walks to draw, top to bottom, by name; every walk of the
#'   GFA in file order when `NULL`
#' @param blocks the blocks along each walk: a BED file or data frame of
#'   `walk`, `start`, `end` and `name`, bp from the walk's first base, a
#'   block read backwards named with a leading `-` or stranded `-`. Each step
#'   of the walk is a block named for its node when `NULL`
#' @param genes a gene file of the walks, BED, GFF3 or GTF as
#'   [bandage_layout()] reads it, each feature on the walk its sequence
#'   names. A feature named for its gene alone, as `coxI`, is the whole gene,
#'   bracketed above its row and named; one named for its gene and more, as
#'   `coxI 5' part`, is a piece of that gene. Each block takes the class of the
#'   features it shares `overlap` bp or more with: `coxI whole` where it
#'   helps build the whole gene, else `piece of coxI` where it holds a piece,
#'   else `no gene`
#' @param ribbons the ribbons to draw in place of those the walks' steps give:
#'   a TSV file or data frame of `upper`, `lower`, `node`, `upper_start`,
#'   `upper_end`, `lower_start`, `lower_end` and `reading`, `same` or
#'   `opposite`. From the steps, each step of a row joins the first step of
#'   the row below on the same node not joined yet, so each pass pairs once
#' @param joins places to mark on a row with a dashed line and a label, as
#'   where two molecules were joined: a data frame of `walk`, `at`, bp from
#'   the walk's first base, and `label`
#' @param overlap the bp a block and a feature share for the block to take
#'   the feature's class, or all of whichever is shorter than that
#' @return a `bandage_synteny_rows`: `rows`, a row per walk, top first, with
#'   its `row` number, `label`, the walk's name, which [autoplot()] writes
#'   beside the row and may be changed, and `bp`; `blocks`, a row per block
#'   with `walk`, `row`, `start`, `end`, `name`, `reversed`, `gene`, `whole`
#'   and `class`, a factor of the whole genes, the pieces of genes and
#'   `no gene`; `genes`, the whole genes on each row, `walk`, `row`, `start`,
#'   `end` and `name`; `ribbons`, as `ribbons` takes them, with `upper_row`;
#'   and `joins`, with `row`
#' @examples
#' circles <- system.file("extdata", "three-circles.gfa", package = "ggbandage")
#' genes <- system.file("extdata", "three-circles-genes.bed", package = "ggbandage")
#' rows <- bandage_synteny_rows(circles, genes = genes)
#' autoplot(rows)
#' @export
bandage_synteny_rows <- function(gfa, walks = NULL, blocks = NULL, genes = NULL,
                                 ribbons = NULL, joins = NULL, overlap = 30) {
  steps <- bandage_walk_steps(gfa)
  order <- if (is.null(walks)) unique(steps$walk) else walks
  missing <- setdiff(order, steps$walk)
  if (length(missing)) {
    stop(sprintf("no walk named %s; the graph has %s", paste(missing, collapse = ", "),
                 listed(unique(steps$walk), 6)), call. = FALSE)
  }
  steps <- steps[steps$walk %in% order, ]
  row_of <- stats::setNames(seq_along(order), order)
  rows <- data.frame(
    row = seq_along(order), walk = order, label = order,
    bp = vapply(order, function(w) max(c(0, steps$end[steps$walk == w])), 0, USE.NAMES = FALSE)
  )
  features <- gene_features(genes)
  features <- features[features$walk %in% order, ]
  laid <- synteny_blocks(blocks, steps)
  laid <- laid[laid$walk %in% order, ]
  laid$row <- unname(row_of[laid$walk])
  laid <- cbind(laid, block_classes(laid, features, overlap))
  whole <- features[features$whole, c("walk", "start", "end", "name")]
  whole$row <- unname(row_of[whole$walk])
  links <- if (is.null(ribbons)) step_ribbons(steps, order) else stated_ribbons(ribbons)
  links$upper_row <- unname(row_of[links$upper])
  marks <- if (is.null(joins)) data.frame(walk = character(), at = numeric(), label = character()) else joins
  marks$row <- unname(row_of[marks$walk])
  structure(
    list(rows = rows, blocks = laid, genes = whole, ribbons = links, joins = marks),
    class = "bandage_synteny_rows"
  )
}

# A gene file's features, each on the walk its sequence names, whole where its
# name is its gene's alone
gene_features <- function(genes) {
  empty <- data.frame(
    walk = character(), start = numeric(), end = numeric(), name = character(),
    family = character(), whole = logical()
  )
  if (is.null(genes)) {
    return(empty)
  }
  data <- genes_spec(genes)$data
  d <- frame(engine()$call("bandage.geneFeatures", read_text(data$url), data$format$type))
  if (!nrow(d)) {
    return(empty)
  }
  family <- sub("\\s.*$", "", d$name)
  data.frame(
    walk = d$refName, start = d$start, end = d$end, name = d$name,
    family = family, whole = family == d$name
  )
}

# The blocks a BED or data frame states, else a block per step named for its
# node
synteny_blocks <- function(blocks, steps) {
  if (is.null(blocks)) {
    return(data.frame(
      walk = steps$walk, start = steps$start, end = steps$end, name = steps$node,
      reversed = steps$strand == "-"
    ))
  }
  d <- if (is.data.frame(blocks)) {
    blocks
  } else {
    bed <- utils::read.delim(blocks, header = FALSE, quote = "", comment.char = "#",
                             colClasses = "character")
    data.frame(
      walk = bed[[1]], start = as.numeric(bed[[2]]), end = as.numeric(bed[[3]]),
      name = bed[[4]], strand = if (ncol(bed) >= 6) bed[[6]] else "."
    )
  }
  strand <- if (is.null(d$strand)) rep(".", nrow(d)) else d$strand
  data.frame(
    walk = d$walk, start = d$start, end = d$end, name = sub("^-", "", d$name),
    reversed = startsWith(d$name, "-") | strand == "-"
  )
}

# Each block's gene: the whole gene it shares `overlap` bp or more with, else
# the gene a piece of which it holds. A block or a feature shorter than
# `overlap` counts where it lies whole in the other
block_classes <- function(blocks, features, overlap) {
  found <- lapply(seq_len(nrow(blocks)), function(i) {
    f <- features[features$walk == blocks$walk[i], ]
    shared <- pmin(f$end, blocks$end[i]) - pmax(f$start, blocks$start[i])
    needed <- pmin(overlap, blocks$end[i] - blocks$start[i], f$end - f$start)
    f <- f[shared > 0 & shared >= needed, ]
    if (any(f$whole)) {
      list(gene = f$family[f$whole][1], whole = TRUE)
    } else if (nrow(f)) {
      list(gene = f$family[1], whole = FALSE)
    } else {
      list(gene = NA_character_, whole = FALSE)
    }
  })
  gene <- vapply(found, `[[`, "", "gene")
  whole <- vapply(found, `[[`, TRUE, "whole")
  families <- sort(unique(c(gene[!is.na(gene)], features$family)))
  class <- ifelse(is.na(gene), NO_GENE, ifelse(whole, paste(gene, "whole"), paste("piece of", gene)))
  data.frame(
    gene = gene, whole = whole,
    class = factor(class, c(paste(families, "whole"), paste("piece of", families), NO_GENE))
  )
}

NO_GENE <- "no gene"

# the classes a line of the legend holds, which fits a figure 8 in wide
LEGEND_CLASSES <- 6

# A ribbon for each step of a row and the first step of the row below on the
# same node not joined yet, twisted where they read the node opposite ways
step_ribbons <- function(steps, order) {
  pairs <- lapply(seq_len(max(0, length(order) - 1)), function(k) {
    a <- steps[steps$walk == order[k], ]
    b <- steps[steps$walk == order[k + 1], ]
    used <- rep(FALSE, nrow(b))
    joined <- lapply(seq_len(nrow(a)), function(i) {
      j <- which(b$node == a$node[i] & !used)[1]
      if (is.na(j)) {
        return(NULL)
      }
      used[j] <<- TRUE
      data.frame(
        upper = order[k], lower = order[k + 1], node = a$node[i],
        upper_start = a$start[i], upper_end = a$end[i],
        lower_start = b$start[j], lower_end = b$end[j],
        reading = if (a$strand[i] == b$strand[j]) "same" else "opposite"
      )
    })
    do.call(rbind, joined)
  })
  do.call(rbind, c(list(data.frame(
    upper = character(), lower = character(), node = character(),
    upper_start = numeric(), upper_end = numeric(), lower_start = numeric(),
    lower_end = numeric(), reading = character()
  )), pairs))
}

stated_ribbons <- function(ribbons) {
  d <- if (is.data.frame(ribbons)) ribbons else utils::read.delim(ribbons, colClasses = c(node = "character"))
  d[c("upper", "lower", "node", "upper_start", "upper_end", "lower_start", "lower_end", "reading")]
}

# A fill for each class: each gene a hue, dark where whole and pale for a
# piece, and no gene light grey
synteny_fills <- function(classes) {
  families <- sub(" whole$", "", classes[endsWith(classes, " whole")])
  hues <- synteny_hues(length(families))
  pale <- grDevices::rgb(t(grDevices::col2rgb(hues) * 0.4 + 255 * 0.6), maxColorValue = 255)
  stats::setNames(
    c(hues, pale, "#dcdcdc"),
    c(paste(families, "whole"), paste("piece of", families), NO_GENE)
  )[classes]
}

# Okabe and Ito's, then Tol's, as bandage-core deals a walk's passes
SYNTENY_HUES <- c(
  "#D55E00", "#0072B2", "#009E73", "#CC79A7", "#E69F00", "#56B4E9", "#882255",
  "#332288", "#999933", "#44AA99", "#661100", "#AA4499", "#117733", "#DDCC77"
)

# A hue a gene, none dealt twice: past the listed ones, hues spread round the
# wheel at a lightness no listed one repeats
synteny_hues <- function(n) {
  more <- max(0, n - length(SYNTENY_HUES))
  c(
    utils::head(SYNTENY_HUES, n),
    grDevices::hcl(h = 360 * (seq_len(more) - 1) / max(1, more), c = 60, l = rep_len(c(40, 58), more))
  )
}

#' Draw synteny rows
#'
#' Each walk's row of block arrows, coloured by class, with its whole genes
#' bracketed and named above it, the ribbons between adjacent rows under the
#' rows, and any joins dashed across their row.
#' @param object a `bandage_synteny_rows`
#' @param ... unused
#' @param ribbons draw the ribbons between adjacent rows
#' @param names write each block's name in it, where the block is 2.5% of the
#'   longest row or more
#' @return a ggplot
#' @exportS3Method ggplot2::autoplot
autoplot.bandage_synteny_rows <- function(object, ..., ribbons = TRUE, names = TRUE) {
  rows <- object$rows
  b <- object$blocks
  y <- stats::setNames(rev(seq_len(nrow(rows))), rows$walk)
  half <- if (ribbons) 0.22 else 0.33
  tip <- max(rows$bp) * 0.01
  b$y <- y[b$walk]
  arrows <- do.call(rbind, c(
    list(data.frame(id = integer(), x = numeric(), y = numeric(), class = factor(levels = levels(b$class)))),
    lapply(seq_len(nrow(b)), function(i) {
      s <- b$start[i]
      e <- b$end[i]
      k <- min(tip, (e - s) / 2)
      xs <- if (b$reversed[i]) c(s, s + k, e, e, s + k) else c(s, e - k, e, e - k, s)
      ys <- b$y[i] + if (b$reversed[i]) c(0, -half, -half, half, half) else c(-half, -half, 0, half, half)
      data.frame(id = i, x = xs, y = ys, class = b$class[i])
    })
  ))
  fills <- synteny_fills(levels(b$class))
  shown <- levels(droplevels(b$class))
  genes <- object$genes
  genes$y <- y[genes$walk] + half + 0.07
  marks <- object$joins
  marks$y <- y[marks$walk]
  wide <- b$end - b$start >= max(rows$bp) * 0.025
  dark <- !is.na(b$gene) & b$whole
  p <- ggplot2::ggplot()
  if (ribbons && nrow(object$ribbons)) {
    p <- p + ggplot2::geom_polygon(
      ggplot2::aes(x, y, group = id),
      data = ribbon_shapes(object$ribbons, y, half),
      fill = "grey55", alpha = 0.35, colour = "white", linewidth = 0.4
    )
  }
  p <- p +
    ggplot2::geom_polygon(
      ggplot2::aes(x, y, group = id, fill = class),
      data = arrows, colour = "white", linewidth = 0.7
    )
  if (names) {
    p <- p + ggplot2::geom_text(
      ggplot2::aes((start + end) / 2, y, label = name),
      data = b[wide, ], size = 3.4, fontface = "bold",
      colour = ifelse(dark[wide], "white", "grey15")
    )
  }
  if (nrow(genes)) {
    ink <- unname(fills[paste(genes$name, "whole")])
    first <- !duplicated(paste(genes$walk, genes$name))
    p <- p +
      ggplot2::geom_segment(
        ggplot2::aes(x = start, xend = end, y = y, yend = y),
        data = genes, colour = ink, linewidth = 1.2
      ) +
      ggplot2::geom_label(
        ggplot2::aes((start + end) / 2, y, label = name),
        data = genes[first, ], colour = ink[first], size = 3.6, fontface = "bold.italic",
        linewidth = 0, label.padding = grid::unit(0.1, "lines")
      )
  }
  if (nrow(marks)) {
    p <- p +
      ggplot2::geom_segment(
        ggplot2::aes(x = at, xend = at, y = y - half - 0.12, yend = y + half + 0.12),
        data = marks, linewidth = 0.9, linetype = "22"
      ) +
      ggplot2::geom_text(
        ggplot2::aes(at, y - half - 0.2, label = label),
        data = marks, size = 3.2, vjust = 1
      )
  }
  p +
    ggplot2::scale_fill_manual(NULL, values = fills, breaks = shown) +
    ggplot2::guides(fill = ggplot2::guide_legend(
      nrow = ceiling(length(shown) / LEGEND_CLASSES), byrow = TRUE
    )) +
    ggplot2::scale_y_continuous(
      NULL, breaks = y, labels = rows$label, expand = ggplot2::expansion(add = c(0.5, 0.7))
    ) +
    ggplot2::scale_x_continuous(
      "bp along each walk from its first base",
      expand = ggplot2::expansion(mult = c(0.005, 0.02))
    ) +
    ggplot2::theme_minimal(base_size = 12) +
    ggplot2::theme(
      panel.grid = ggplot2::element_blank(), legend.position = "top",
      axis.text.y = ggplot2::element_text(face = "bold", colour = "grey10"),
      axis.ticks.x = ggplot2::element_line()
    )
}

# Each ribbon as a band from its stretch of the upper row to its stretch of
# the lower, eased, and crossed over where the rows read the node opposite ways
ribbon_shapes <- function(ribbons, y, half, steps = 24) {
  t <- seq(0, 1, length.out = steps)
  ease <- t * t * (3 - 2 * t)
  do.call(rbind, lapply(seq_len(nrow(ribbons)), function(i) {
    r <- ribbons[i, ]
    same <- r$reading == "same"
    to_left <- if (same) r$lower_start else r$lower_end
    to_right <- if (same) r$lower_end else r$lower_start
    left <- r$upper_start + (to_left - r$upper_start) * ease
    right <- r$upper_end + (to_right - r$upper_end) * ease
    top <- y[[r$upper]] - half
    bottom <- y[[r$lower]] + half
    along <- top + (bottom - top) * t
    data.frame(id = i, x = c(left, rev(right)), y = c(along, rev(along)))
  }))
}
