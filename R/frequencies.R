#' Each node's frequency from a graph VCF
#'
#' Turns a VCF whose alleles are paths through the graph into the passes per
#' haplotype through each node, for `bandage_layout(frequencies = )`.
#'
#' - **In:** a VCF with each allele's path in `INFO/AT`, as `vg deconstruct`
#'   writes for a graph's own haplotypes, and as `vg call` writes for a
#'   genotyped cohort
#' - **Out:** a node's frequency is the sum, over the alleles that pass it, of
#'   each allele's frequency times its passes. A node on every allele of a site
#'   gets 1; a node only a 5% allele passes twice gets 0.1
#' - It counts passes, so a node the alleles pass more than once, as a
#'   repeat's, can get more than 1. The `frequency` a layout counts from its
#'   walks is the share of the haplotypes that pass the node, each counted
#'   once, and never passes 1; [bandage_layout()] draws a `frequencies` table
#'   as given, in place of that share
#' - An allele's frequency is `AF`, else `AC / AN`, else its share of the
#'   called genotypes. The reference allele takes the rest. `AF` and `AC` count
#'   where they give a number for each alternate allele in `AT` and `AN` is
#'   not 0
#' - A site with no allele called, or with none of the three, is left out with
#'   a warning, because its frequencies are unknown
#' - Where the VCF has `LV`, only top-level sites (`LV=0`) count, because a
#'   nested site's frequencies are within its parent's alleles and the
#'   parent's paths already pass its nodes
#' - A node in several sites, such as one two sites share as an end, takes its
#'   largest frequency
#'
#' Node ids in `AT` are the base-level graph's, so they match the nodes of a
#' cut from a walk file or a GBZ, not the segments of an rGFA index.
#' @param vcf path or URL of the VCF, plain or gzipped. A bgzipped VCF with a
#'   `.tbi` or `.csi` beside it is read only under `region`
#' @param region a 1-based locus, such as `"chr4:68,500,000-68,680,000"`; the
#'   whole file when `NULL`
#' @return a data frame of `name`, the node id, and `frequency`
#' @export
vcf_frequencies <- function(vcf, region = NULL) {
  records <- vcf_records(vcf, region)
  records <- Filter(counted_site, records)
  per_site <- lapply(records, site_frequencies)
  unknown <- sum(vapply(per_site, is.null, NA))
  if (unknown) {
    warning(sprintf(
      "%d of %d sites give no frequency for each allele in AT, by AF, AC and AN or called genotypes, and are left out",
      unknown, length(records)
    ), call. = FALSE)
  }
  name <- unlist(lapply(per_site, names))
  frequency <- unlist(per_site, use.names = FALSE)
  if (!length(name)) {
    return(data.frame(name = character(), frequency = numeric()))
  }
  most <- tapply(frequency, name, max)
  data.frame(name = names(most), frequency = as.numeric(most), row.names = NULL)
}

vcf_records <- function(vcf, region) {
  index <- if (!is.null(region)) index_of(vcf)
  text <- if (is.null(index)) {
    read_text(vcf)
  } else {
    engine()$call(
      "bandage.indexedLines",
      c(list(file = vcf, index = index), parse_region(region)),
      await = TRUE
    )
  }
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  lines <- lines[nzchar(lines) & !startsWith(lines, "#")]
  records <- strsplit(lines, "\t", fixed = TRUE)
  if (is.null(index) && !is.null(region)) {
    locus <- parse_region(region)
    keep <- vapply(records, function(r) {
      pos <- as.numeric(r[2])
      sub(".*#", "", locus$refName) == sub(".*#", "", r[1]) &&
        pos <= locus$end && pos + nchar(r[4]) - 1 > locus$start
    }, logical(1))
    records <- records[keep]
  }
  records
}

# NULL where the record lacks the key or gives it as `.`, VCF's missing value
info_field <- function(info, key) {
  m <- regmatches(info, regexpr(sprintf("(^|;)%s=[^;]*", key), info))
  value <- sub("^;?[^=]*=", "", m)
  if (length(value) && value != ".") value
}

# Each allele's frequency, the reference's first, or NULL where the record
# gives none for some allele or has none called
allele_frequencies <- function(record, alleles) {
  info <- record[8]
  numbers <- function(key) {
    v <- info_field(info, key)
    v <- if (is.null(v)) character() else strsplit(v, ",", fixed = TRUE)[[1]]
    as.numeric(replace(v, v == ".", NA))
  }
  per_alt <- function(v) length(v) == alleles - 1 && !anyNA(v)
  an <- numbers("AN")
  af <- numbers("AF")
  ac <- numbers("AC")
  none_called <- length(an) == 1 && an %in% 0
  alt <- if (per_alt(af) && !none_called) {
    af
  } else if (per_alt(ac) && length(an) == 1 && !anyNA(an) && !none_called) {
    ac / an
  } else {
    called <- called_alleles(record)
    if (!length(called) || max(called) >= alleles) return(NULL)
    tabulate(called + 1, alleles)[-1] / length(called)
  }
  c(max(0, 1 - sum(alt)), alt)
}

called_alleles <- function(record) {
  if (length(record) < 10) return(integer())
  gt <- sub(":.*", "", record[-(1:9)])
  calls <- unlist(strsplit(gt, "[/|]"))
  as.integer(calls[calls != "."])
}

# Whether a record is a top-level site whose alleles are paths
counted_site <- function(record) {
  level <- info_field(record[8], "LV")
  !is.null(info_field(record[8], "AT")) && (is.null(level) || level == "0")
}

# A site's frequency for each node its alleles pass, named by node id, or NULL
# where the alleles' frequencies are unknown
site_frequencies <- function(record) {
  paths <- strsplit(info_field(record[8], "AT"), ",", fixed = TRUE)[[1]]
  freq <- allele_frequencies(record, length(paths))
  if (is.null(freq)) return(NULL)
  steps <- lapply(strsplit(paths, "[<>]"), function(s) s[!s %in% c("", ".")])
  node <- unlist(steps)
  passes <- rowsum(rep(freq, lengths(steps)), node, reorder = FALSE)
  stats::setNames(passes[, 1], rownames(passes))
}
