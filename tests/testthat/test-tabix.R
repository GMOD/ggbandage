pggb <- test_path("testdata", "ecoli_pggb_subgraph.gfa")
index <- test_path("testdata", "ecoli_pggb")
rgfa_index <- test_path("testdata", "ecoli_rgfa.segs.bed.gz")
format2 <- test_path("testdata", "ecoli_pggb_format2.graph.bed.gz")
bare_nodes <- function(g) sub("[+-]$", "", unique(g$nodes$node))

test_that("a window over a whole index draws the graph the GFA does", {
  whole <- bandage_layout(pggb, sites = list(small = list(show = TRUE)))
  cut <- bandage_layout(index, region = "K12#1#chr:1004500-1004961", sites = list(small = list(show = TRUE)))
  expect_setequal(bare_nodes(cut), bare_nodes(whole))
  expect_equal(length(unique(cut$edges$edge)), length(unique(whole$edges$edge)))
})

test_that("a window cuts the graph to what lies under it", {
  g <- bandage_layout(
    rgfa_index,
    layout = "anchored",
    region = "K12#1#chr:993,301-1,000,000"
  )
  expect_setequal(
    bare_nodes(g),
    c("s322", "s323", "s324", "s325", "s1727", "s1728")
  )
})

test_that("a sequence name finds the PanSN name that ends with it", {
  g <- bandage_layout(index, region = "chr:1004500-1004961")
  expect_s3_class(g, "bandage_layout")
})

test_that("a manifest names its index relative to itself", {
  dir <- tempfile()
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  file.copy(Sys.glob(paste0(index, "*")), dir)
  manifest <- file.path(dir, "x.graph.json")
  writeLines('{"schema": 1, "index": "ecoli_pggb"}', manifest)
  g <- bandage_layout(manifest, region = "K12#1#chr:1004500-1004961")
  expect_s3_class(g, "bandage_layout")
})

test_that("a format 2 index draws the graph its format 1 pair does", {
  region <- "K12#1#chr:1004500-1004961"
  one <- bandage_layout(index, region = region)
  two <- bandage_layout(format2, region = region)
  expect_equal(two$spec$data$format$type, "tabix")
  expect_setequal(bare_nodes(two), bare_nodes(one))
  expect_equal(length(unique(two$edges$edge)), length(unique(one$edges$edge)))
})

test_that("a .graph.bed.gz file, its prefix, or a format 2 manifest names a format 2 index", {
  prefix <- sub("\\.graph\\.bed\\.gz$", "", format2)
  expect_true(is_tabix_graph(format2))
  expect_true(is_tabix_graph(prefix))
  expect_true(is_tabix_graph("https://host/x.graph.bed.gz?token=1"))
  expect_equal(tabix_files(prefix), tabix_files(format2))

  dir <- tempfile()
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  file.copy(Sys.glob(paste0(index, ".*.bed.gz*")), dir)
  for (f in Sys.glob(paste0(format2, "*"))) {
    file.copy(f, file.path(dir, sub("ecoli_pggb_format2", "ecoli_pggb", basename(f))))
  }
  both <- file.path(dir, "ecoli_pggb")
  expect_named(tabix_files(both), c("graph", "graphIndex"))
  expect_named(tabix_files(paste0(both, ".segs.bed.gz"))[1], "segments")

  manifest <- file.path(dir, "x.graph.json")
  writeLines('{"schema": 1, "format": 2, "index": "ecoli_pggb"}', manifest)
  expect_named(tabix_files(manifest), c("graph", "graphIndex"))
  expect_setequal(
    bare_nodes(bandage_layout(manifest, region = "K12#1#chr:1004500-1004961")),
    bare_nodes(bandage_layout(format2, region = "K12#1#chr:1004500-1004961"))
  )
  writeLines('{"schema": 1, "format": 3, "index": "ecoli_pggb"}', manifest)
  expect_error(tabix_files(manifest), "format 3")
})

test_that("a signed .graph.bed.gz URL keeps its query on the index", {
  skip_on_os("windows")
  signed <- paste0("file://", normalizePath(format2), "?token=1")
  expect_equal(tabix_files(signed)$graph, signed)
  expect_match(tabix_files(signed)$graphIndex, "\\.graph\\.bed\\.gz\\.tbi\\?token=1$")
  expect_s3_class(bandage_layout(signed, region = "K12#1#chr:1004500-1004961"), "bandage_layout")
})

test_that("a URL's query, as a signed URL carries, stays on every file read beside it", {
  skip_on_os("windows")
  url <- function(path) paste0("file://", normalizePath(path), "?token=1")
  walks <- test_path("testdata", "ecoli_pggb.K12.walks.gz")
  expect_s3_class(
    bandage_layout(url(walks), region = "chr:1004500-1004961"),
    "bandage_layout"
  )
  segs <- url(paste0(index, ".segs.bed.gz"))
  expect_match(tabix_files(segs)$links, "\\.links\\.bed\\.gz\\?token=1$")
  expect_match(tabix_files(segs)$linksIndex, "\\.links\\.bed\\.gz\\.tbi\\?token=1$")
  expect_s3_class(
    bandage_layout(segs, region = "K12#1#chr:1004500-1004961"),
    "bandage_layout"
  )
  expect_equal(
    sibling("https://host/d/x.graph.json?token=1", "sub/idx"),
    "https://host/d/sub/idx?token=1"
  )
  gfa <- graph_source(url(test_path("testdata", "ecoli_pggb_subgraph.gfa")), NULL, NULL, "auto", 0)
  expect_equal(gfa$name, "ecoli_pggb_subgraph.gfa")
})

test_that("an index without a region, or with one it lacks, says so", {
  expect_error(bandage_layout(index), "region")
  expect_error(bandage_layout(index, region = "chrZ:1-100"), "not in the index")
  expect_error(bandage_layout(index, region = "chr"), "not a region")
})

test_that("a missing index file is named in the error, and the engine recovers", {
  expect_error(
    bandage_layout("nowhere/x.segs.bed.gz", region = "chr:1-100"),
    "nowhere/x.segs.bed.gz.tbi does not exist"
  )
  expect_s3_class(
    bandage_layout(index, region = "chr:1004500-1004961"),
    "bandage_layout"
  )
})

test_that("a contig-layout index draws what the anchored one does, one hop out", {
  region <- "K12#1#chr:1004500-1004961"
  expect_setequal(
    bare_nodes(bandage_layout(test_path("testdata", "ecoli_contig"), region = region)),
    bare_nodes(bandage_layout(index, region = region))
  )
})

test_that("an index with a .csi in place of a .tbi reads the same", {
  region <- "K12#1#chr:1004500-1004961"
  expect_equal(
    bandage_layout(test_path("testdata", "ecoli_pggb_csi"), region = region)$nodes,
    bandage_layout(index, region = region)$nodes
  )
})

test_that("a byte range reads the same from a file and from a URL", {
  skip_on_os("windows")
  file <- paste0(index, ".segs.bed.gz")
  url <- paste0("file://", normalizePath(file))
  for (range in list(c(0, 100), c(10, 20), c(0, -1), c(5, -1))) {
    expect_identical(
      url_range(url, range[1], range[2]),
      file_range(file, range[1], range[2])
    )
  }
})

test_that("a server that ignores Range is read once, and yields the bytes asked for", {
  file <- paste0(index, ".segs.bed.gz")
  whole <- readBin(file, "raw", file.size(file))
  fetched <- 0
  local_mocked_bindings(
    curl_fetch_memory = function(url, handle) {
      fetched <<- fetched + 1
      list(status_code = 200L, content = whole)
    },
    .package = "curl"
  )
  whole_bodies$clear()
  url <- "https://example.org/x.segs.bed.gz"
  for (range in list(c(0, 100), c(10, 20), c(5, -1), c(0, 1e6))) {
    expect_identical(
      url_range(url, range[1], range[2]),
      file_range(file, range[1], range[2])
    )
  }
  expect_equal(fetched, 1)
  whole_bodies$clear()
})

test_that("a remote file's existence is asked with a one-byte GET, which a presigned URL allows", {
  asked <- NULL
  local_mocked_bindings(
    curl_fetch_memory = function(url, handle) {
      asked <<- curl::handle_data(handle)
      list(status_code = if (grepl("vcf.gz.tbi", url, fixed = TRUE)) 206L else 403L, content = raw(1))
    },
    .package = "curl"
  )
  expect_equal(index_of("https://example.org/x.vcf.gz?token=1"), "https://example.org/x.vcf.gz.tbi?token=1")
  expect_null(index_of("https://example.org/x.vcf"))
  expect_false(isTRUE(asked$nobody))
})

test_that("a file:// URL reads as its local path, with or without a query", {
  file <- paste0(index, ".segs.bed.gz")
  url <- paste0("file://", normalizePath(file), "?v=1")
  expect_identical(fetch_range(url, "10", "20"), file_range(file, 10, 20))
  expect_error(fetch_range("/no/such.gz", 0, 10), "does not exist")
})

test_that("the engine refuses to start in a process other than the one that loaded it", {
  expect_false(engine_forked(Sys.getpid()))
  expect_true(engine_forked(Sys.getpid() + 1L))
})

test_that("a forked worker refuses the engine, started or not", {
  skip_on_os("windows")
  engine()
  in_fork <- function(f) parallel::mccollect(parallel::mcparallel(f()))[[1]]
  expect_match(in_fork(function() tryCatch(engine(), error = conditionMessage)),
    "forked worker")
  expect_match(in_fork(function() {
    assign("ctx", NULL, envir = environment(engine))
    tryCatch(engine(), error = conditionMessage)
  }), "forked worker")
})

test_that("a range past the end of a file is empty or short, never an error", {
  file <- paste0(index, ".segs.bed.gz")
  size <- file.size(file)
  expect_length(file_range(file, 0, 1e6), size)
  expect_length(file_range(file, size - 10, 1e6), 10)
  expect_length(file_range(file, size + 5, 100), 0)
  expect_length(file_range(file, 3, 0), 0)
})

test_that("a region parses from the browser's 1-based locus", {
  expect_equal(
    parse_region("GRCh38#0#chr6:31,000,001-31,100,000"),
    list(refName = "GRCh38#0#chr6", start = 31000000, end = 31100000)
  )
  expect_error(parse_region("chr6:0-100"), "1 <= start <= end")
  expect_error(parse_region("chr6:500-100"), "1 <= start <= end")
  expect_equal(parse_region("chr6:7-7")[c("start", "end")], list(start = 6, end = 7))
  expect_equal(parse_region("chr6:7")[c("start", "end")], list(start = 6, end = 7))
  expect_equal(
    parse_region(" chr6:1,001..2,000 ")[c("start", "end")],
    list(start = 1000, end = 2000)
  )
})

test_that("the bundle's TextDecoder reads long ASCII runs and UTF-8 alike", {
  ctx <- engine()
  text <- paste0(strrep("a", 9000), "é∑\U0001F600", strrep("b", 10))
  expect_identical(
    ctx$call("s => new TextDecoder().decode(new TextEncoder().encode(s))", text),
    text
  )
  expect_identical(
    ctx$eval("new TextDecoder().decode(new Uint8Array([0x61, 0xff, 0x62]))"),
    "a�b"
  )
})

test_that("a file's size is asked of a local path, a file:// URL, or the server's Content-Range", {
  file <- paste0(index, ".segs.bed.gz")
  size <- sprintf("%.0f", file.size(file))
  expect_identical(fetch_size(file), size)
  expect_identical(fetch_size(paste0("file://", normalizePath(file), "?v=1")), size)
  expect_error(fetch_size("/no/such.gz"), "does not exist")
  asked <- NULL
  local_mocked_bindings(
    curl_fetch_memory = function(url, handle) {
      asked <<- curl::handle_data(handle)
      if (grepl("whole", url)) {
        list(status_code = 200L, content = as.raw(1:7), headers = raw())
      } else {
        list(
          status_code = 206L, content = raw(1),
          headers = charToRaw("HTTP/1.1 206 Partial Content\r\nContent-Range: bytes 0-0/12345\r\n\r\n")
        )
      }
    },
    .package = "curl"
  )
  whole_bodies$clear()
  expect_identical(fetch_size("https://example.org/x.walks.gz?token=1"), "12345")
  expect_false(isTRUE(asked$nobody))
  expect_identical(fetch_size("https://example.org/whole.walks.gz"), "7")
  expect_identical(url_range("https://example.org/whole.walks.gz", 2, 3), as.raw(3:5))
  whole_bodies$clear()
})

test_that("the engine groups digits as a browser does, where R's V8 has no ICU", {
  ctx <- engine()
  expect_identical(ctx$eval("(1234567.5).toLocaleString('en-US')"), "1,234,567.5")
  expect_identical(ctx$eval("(-999).toLocaleString() + ' ' + (0.12345).toLocaleString()"), "-999 0.123")
})

test_that("the engine loads and lays out, labels and keys a graph in a V8 with no Intl and no collation, and defines neither", {
  ctx <- V8::v8()
  ctx$eval("delete globalThis.Intl; String.prototype.localeCompare = function () { throw new Error('collated') }")
  ctx$source(system.file("js", "bandage.js", package = "ggbandage"))
  expect_identical(ctx$eval("typeof Intl"), "undefined")
  drawn <- function(spec) {
    ctx$call(
      "(text, spec) => bandage.figure({ text }, 'pggb', spec).then(d => [d.nodes.node.length, d.labels.text.length, d.meta.graphKey.text.length])",
      read_text(pggb), spec,
      await = TRUE
    )
  }
  lifted <- drawn(list(walks = list(list(name = "K12"), list(name = "IAI39"))))
  expect_gt(lifted[1], 0)
  expect_gt(lifted[3], 2)
  # the reference of a graph with walks carries no length, so the labels are
  # those of a graph without walks
  labelled <- ctx$call(
    "(text, spec) => bandage.figure({ text }, 'rgfa', spec).then(d => d.labels.text.length)",
    read_text(test_path("testdata", "ecoli_rgfa_slice.gfa.gz")), list(labels = list(lengths = list(show = TRUE))),
    await = TRUE
  )
  expect_gt(labelled, 0)
  rows <- ctx$call("(text) => bandage.walkRows({ text }, 'pggb', {}).then(r => r.rows.name.length)", read_text(pggb), await = TRUE)
  expect_gt(rows, 1)
})
