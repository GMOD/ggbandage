# Developing

## How ggbandage works

ggbandage runs the same JavaScript as
[panbandage](https://github.com/GMOD/panbandage) and the JBrowse graph genome
viewer plugin, bundled into `inst/js/bandage.js`, which R runs in the embedded
V8 engine:

- [@jbrowse/bandage-core](https://github.com/GMOD/bandage-core): layout and
  drawing
- [@jbrowse/graph-fmmm-layout](https://github.com/GMOD/graph-fmmm-layout):
  Bandage's force-directed layout (FMMM), compiled from C++ to wasm
- [@jbrowse/graph-stress-layout](https://github.com/GMOD/graph-stress-layout):
  the reference-anchored stress layout
- [gfa-to-tabix](https://github.com/GMOD/gfa-to-tabix): writes walk files and
  node and link indexes
- [@gmod/gfa-tabix](https://github.com/GMOD/gfa-tabix-js): cuts a region out of
  a walk file or a node and link index

`bandage_layout()` builds a graph spec from its arguments and hands it to the
bundle with the GFA text, or with the location of a walk file and a `region`.
For a walk file, R fetches each byte range the cut asks for, so only the blocks
under the region are read. bandage-core lays the graph out and returns its
nodes, edges, walks and labels as tables, which R turns into data frames for the
`geom_bandage_*()` layers.

## Reading gfa-to-tabix files

`bandage_layout()`, `bandage_walk_rows()` and `bandage_gfa()` read the part of a
[gfa-to-tabix](https://github.com/GMOD/gfa-to-tabix) walk file or segment index
under a `region`. JavaScript in V8 cuts the graph to GFA text, and R fetches
every byte it reads.

### Walk files

- **In:** a `<prefix>.<sample>.walks.gz` from `gfa-to-tabix --walks`, in walk
  format 8 (gfa-to-tabix 5.0 or later), with its directory
  `<prefix>.<sample>.walks.gz.idx` beside it, and a `region`. A format 7 file
  fails with gfa-tabix's `WalkFormatError`, which asks for a rebuild
- **Out:** the reference over the region, `context` bp past each end, the walks
  of the `haplotypes` asked for, and every departure from the reference over the
  cut, as graph tables
- `walkCut` in `scripts/walks-cut.mjs` opens the file as
  [@gmod/gfa-tabix](https://github.com/GMOD/gfa-tabix-js)'s
  `new WalkFile({ walksFilehandle, idxFilehandle })`, where `openFile` gives
  each a handle over the R byte-range callback below: one for the file and one
  for its `.idx`, named from the file's location, before any query string. It
  then calls `getGraphForRange`, as panbandage does
- `bandage_layout()` and `bandage_walk_rows()` send the cut's request, not its
  text: `bandage.figure` and `bandage.walkRows` cut in V8 and hand the tables to
  bandage-core's `loadGraph`. GFA has no line for a departure or for the bp a
  cut trimmed off a walk, which walk rows and the layout's walk keys read.
  `bandage_gfa()` writes the cut as GFA with `graphTablesGFA`, which drops both
- `bandage.figure` reads the spec R built through bandage-core's `graphSpecOf`,
  which refuses a key the grammar does not have, sets `data.region` to the
  region the cut anchored to, and hands the text or the tables to
  `laidOutGraph`, which runs the spec's `transform` and refuses a layout mode
  that draws no nodes. `figureData` then resolves the spec on the graph and
  draws it as tables, every row with its grammar fields and a `mark` naming what
  paints it, expands a walk named by a `#`-boundary prefix, and keeps the genes
  `genes.show` and `genes.data.names` keep. It returns as `fallbacks` each key
  the drawing was made without, a record of `path`, `code`, `level`, `stated`,
  `drew` and `reason`, of which `warn_fallbacks()` warns of every one whose
  `level` is `unhonoured` or `inapplicable`, as `path` then `reason`, and of the
  `walk-unmatched` names under `walks` together with the walks the graph has; a
  `default`, what the graph chose for a key left unset, is not said. The bundle
  adds the resolved spec as JSON, so its lists stay lists in R
- `bandage.walkRows` reads a gene file as `bandage.figure` does, through
  `backboneGenes`, and places the genes on the reference's row with core's
  `shownGenes`, `genesOnRow` and `placeRowGenes`, as core's `bandage-figure`
  does for its walk rows
- `bandage.scaledColors` and `bandage.scaledWidths` run core's compiled scales
  over values R sends, which the `scale_*_bandage_*()` scales map with, and
  `bandage.statedSpec` reads a spec and writes only what differs from core's
  defaults, for `bandage_spec()`
- `bandage_layout()`'s `data = list(links = )` and `bandage_gfa()`'s `links`
  reach the cut as gfa-tabix's option of the same name and values. Links drawn:
  `"walked"`, the default, walked by the haplotypes shown, or `"between"`, taken
  by any haplotype between the nodes shown. `bandage_walk_rows()` and
  `bandage_walk_steps()` read walks alone, so their cuts stay on `"walked"`
- Where the spec folds a walk file to threads, `bandage.figure` reads the region
  through `foldedCut`, core's `foldedWalks`: runs in place of steps, as
  `bandage-figure` reads it. It gives nothing for a spec that draws what runs
  lack, and `walkCut` reads that. HPRC 2.1 with every haplotype, over the
  network on 2026-12-31: chr1:109,655,000-109,745,000 in 2.0 s for 12.1 s cut,
  and chr1:25,260,000-25,420,000 in 2.4 s for 19.9 s
- The cut takes gfa-tabix's `CUT_PRESETS.figure`: the browser readers'
  `context`, `contained` and `attachBp`, so a region draws the graph panbandage,
  the JBrowse graph plugin and sequenceTubeMap draw, with the step, byte and
  departure-read budgets lifted, since R asks for one region and waits
- `unabridged_option` alone turns R's `unabridged`, from the argument or
  `bandage_layout()`'s `data = list(unabridged = )`, into the value gfa-tabix's
  option of that name and the spec's `data.unabridged` take: `"auto"`, `"all"`
  for `TRUE`, `"none"` for `FALSE`, an array of names, or `{ only }` an array of
  names. No logical reaches the reader. `stated_unabridged` makes the argument
  and the spec's one value
- gfa-tabix chooses the walks to read in full: under `"auto"` as many as fit its
  `WALK_BUDGETS`, since the preset's own budgets are lifted, and the walks named
  or every walk under `"all"` against the preset's budgets, so in R they are
  missed only where their bytes cannot be read. A test holds a cut to
  `unabridgedStepBudget` through the request's `limits`, which is the only way a
  walk comes back `tooLarge`, or `crowded`, left length only to make room for
  those read in full. Nothing in the package switches on those two: a hollow
  walk of any `status` is counted, keyed and drawn alike, and `missedErrorText`
  words each for a walk asked for
- `walkCut` is the one place that reads gfa-tabix's result. The read returns
  whether or not it read the haplotypes asked for, so `walkCut` stops itself:
  with gfa-tabix's `unmatchedText` for print, which bandage-core re-exports,
  where `abridged.unmatched` has a name that matches no haplotype of the cut,
  and with its `missedErrorText` where `missedWalks(abridged)` is not empty
- `walkCut` returns the cut's `abridged`, its `walks` each with a `status` and
  its `haplotypes`, for bandage-core's keys, which `bandage.figure` passes to
  `figureData`, and `message`, which `say_length_only` prints: gfa-tabix's
  `hollowMessageText` over the region as R wrote it, then a sentence for each
  haplotype whose `status` is `failed`. The message is empty under `"all"`,
  `"none"` and `{ only }`, which name what is read
- A walk row's stretch with its length only has the `kind` `abridged` in `runs`.
  The object's `abridged` holds bandage-core's `abridgedKeyText` for print as
  `label`, its `abridgedCountText` as `count`, the hollow mark's inks, and
  `marks`, each stretch with gfa-tabix's `hollowMarkText`
- A cut at KIV-2 with five HPRC haplotypes took about 3 s from the hosted format
  5 file

### Segment indexes

```
bandage_layout()            R/engine.R
  is_tabix_graph()          R/tabix.R    the input is a segment index
  tabix_files()             R/tabix.R    the files: format 2's .graph.bed.gz, or format 1's
                                         segs and links, each with a .tbi or .csi
  parse_region()            R/standalone-byte-ranges.R    "chr6:1,001-2,000" to chr6, 1000, 2000
  bandage.cutTabix()        scripts/tabix-cut.mjs, in V8
    @gmod/tabix             asks its filehandles for bytes
      console.r.call()      V8 calls back into R, synchronously
        fetch_range()       R/standalone-byte-ranges.R    reads a local file or sends a Range request
    GfaTabixFile            @gmod/gfa-tabix: getGraphForRange() gives the
                            segments and links under the region, as GFA text
  bandage.figure()          scripts/figure.mjs: bandage-core lays the GFA out,
                            as for any GFA file
```

- The cut gives each segment `LN`, `SN`, `SO` and `SR` tags and `SM` where the
  index has it; the `anchored` layout anchors on the reference through them
- gfa-to-tabix 2.0 writes format 2, one `<prefix>.graph.bed.gz` with a row per
  node and per link. Format 1, from earlier versions or `--format 1`, puts them
  in `<prefix>.segs.bed.gz` and `<prefix>.links.bed.gz`. Each file has a `.tbi`
  or `.csi`
- ggbandage reads either. A local prefix reads `.graph.bed.gz` where that
  exists, and a `.graph.json` manifest's `format` field names the format, 1
  where the field is missing
- The default `anchored` layout files every row under the reference interval its
  bubble hangs from, so one query per file returns the whole graph under a
  region, however deeply alleles nest
- A `contig` index files rows by the segment's own coordinate. The cut follows
  links one hop past the region and reads once more to close each allele it
  reached, as the JBrowse graph plugin's view does
- The index [README](https://github.com/GMOD/gfa-to-tabix#readme) lists the
  columns

### Which links a segment-index cut keeps

On an anchored index, a query returns links the drawing does not need along with
those it does. The cut keeps a link when:

- one of its segments came back from the same query
- its two ends are backbone on opposite sides of the region, as a deletion
  spanning the region is
- both its segments are already in the cut

The cut also adds the segments at the far end of each kept link, so a window
shows the neighbour each edge leads to. The JBrowse graph plugin cuts with the
same `GfaTabixFile`, so the two draw the same cut.

### A segment index at HPRC scale

jbrowse.org hosts the release 2.1 Minigraph-Cactus graph's anchored index for
the
[JBrowse HPRC tutorial](https://jbrowse.org/jb2/docs/tutorials/pangenome_hprc/),
and a [README.txt](https://jbrowse.org/demos/hprc/README.txt) that records how
it was built. The index has 759,223 segments, and its format 2 file,
`hprc-v2.1-mc-grch38.anchored.graph.bed.gz`, is 29 MB with a 290 kB `.tbi`.
Timed on 2026-10-30 over a home connection, with `layout = "anchored"`:

| Region                                | Span   | Nodes drawn | Downloaded | Time  |
| ------------------------------------- | ------ | ----------- | ---------- | ----- |
| chr6:160,616,004-160,646,753          | 31 kb  | 29          | 0.5 MB     | 0.2 s |
| chr6:160,000,000-161,500,000          | 1.5 Mb | 395         | 0.5 MB     | 0.2 s |
| chr6:29,700,000-33,200,000            | 3.5 Mb | 1,311       | 0.6 MB     | 0.2 s |
| chr6:28,000,000-34,000,000            | 6 Mb   | 1,702       | 0.6 MB     | 0.3 s |
| GRCh38#0#chr1:100,000,000-110,000,000 | 10 Mb  | 1,421       | 0.6 MB     | 0.3 s |

- Each cut makes three range requests, for the whole `.tbi`, which every cut
  pays, the header block and the rows under the region
- The format 1 pair beside it, an 11 MB segment file and a 20 MB link file,
  costs four requests and 0.7 to 1.0 MB for the same cuts
- The chr1 row names GRCh38 in full, because gfa-to-tabix 2.0 also filed rows of
  the format 2 file under `CHM13#0#chr1` and `HG002#1#chr1`, which a bare `chr1`
  matches too
- The 3.5 Mb plot is too dense to read as a figure, so the table times the fetch
  and the cut, not a layout of that many nodes
- At the KIV-2 window, htslib's `tabix` returns 27 node rows and 46 link rows.
  The drawing has those 27 segments plus 2 that links reach, and 42 edge curves,
  because the cut drops the links that touch nothing in it

## Why the bytes come from R

V8 has no file system or network access, so `rangeFile` in `v8-host.mjs` gives
`@gmod/tabix` and gfa-tabix's `WalkFile` a filehandle whose
`read(length, position)` calls `ggbandage:::fetch_range` through
`console.r.call`, and whose `stat()` calls `ggbandage:::fetch_size`. Walk files,
their `.idx` directories and segment indexes all read through it.

- `console.r.call` is synchronous, so the tabix promises settle without an event
  loop
- V8 passes every argument to R as a string, so `fetch_range` converts them
- R returns a raw vector, and V8 hands it to JavaScript as a base64 string in an
  array, wrapped every 76 characters. `rangeFile` strips the whitespace and
  decodes it with `fromBase64`
- A URL becomes one `Range` request per call through `curl`. A local file, or a
  `file://` URL, is read with `seek` and `readBin`
- A length of `-1` means the whole file, which the readers use for the `.tbi`
  and the `.idx`
- `fetch_size` answers a local file's size, or the total a server's
  `Content-Range` states for a one-byte GET, which a presigned URL allows where
  a HEAD is not. gfa-tabix checks it against the byte count the `.idx` states,
  and takes 0, which a server stating no size gives, as unknown
- A range that runs past the end of a file returns the bytes that exist, and an
  HTTP 416 reads as no bytes, because the reader asks for whole 64 kB blocks
  near the end of small files
- A server without range support, such as `python -m http.server`, answers `200`
  with the whole file. `url_range` cuts the asked-for bytes from it and keeps
  the body for later reads, up to 1 GB of bodies in all
- An R error in `fetch_range`, such as a missing file or an HTTP error status,
  reaches the caller as the error message, and the V8 context stays usable

[ggjbrowse](https://github.com/GMOD/ggjbrowse) reads BAM, VCF and other indexed
files into V8 the same way, through `read_range()` in its `R/engine.R`. Its
[data flow](https://github.com/GMOD/ggjbrowse/blob/main/docs/dataflow.md) page
walks one call through that loop. The two packages differ in the callback:

- ggjbrowse returns a status, the file size and the bytes, which the JBrowse
  adapters check. ggbandage returns the bytes alone, which is all the tabix
  reader needs
- ggjbrowse defers the engine's warnings until the V8 call returns. ggbandage
  defers nothing, so an error in `fetch_range` ends the call

## Code shared with ggtubemap and ggjbrowse

ggbandage holds the one copy of the helpers its sibling packages share. The
siblings import them with `usethis::use_standalone()` and check their copies
against it.

| File                         | Holds                                                                   | Imported by                       |
| ---------------------------- | ----------------------------------------------------------------------- | --------------------------------- |
| `R/standalone-v8-host.R`     | `is_url`, `beside`, `bare_name`, the V8 fork guard                      | ggtubemap, ggjbrowse              |
| `R/standalone-byte-ranges.R` | `parse_region`, `fetch_range` and its readers, `index_of`, `read_lines` | ggtubemap                         |
| `scripts/v8-host.mjs`        | V8's missing browser globals, `rangeFile`                               | ggtubemap, as `tools/v8-host.mjs` |

- Change a helper here and push. Then in each sibling,
  `check-standalone.sh --update <sha>` (in ggtubemap's `tools/`, ggjbrowse's
  `scripts/`) copies every file again from that commit, with the header
  `usethis::use_standalone()` writes
- Each sibling's `Standalone files` workflow fails when a copy differs from
  ggbandage at the commit its header names, and weekly when ggbandage's main has
  changed the file since
- The shared files are under the Unlicense, a public-domain dedication, so a
  GPL, MIT or Apache package can include them

## The engine bundle

`inst/js/bandage.js` is bandage-core, the tabix reader and gfa-tabix bundled for
V8, committed so installing needs no JavaScript toolchain. Its first line names
the core release it was built from, the one `package.json` pins. To take the
latest releases by hand:

```console
scripts/update-deps.sh
```

- The `bundle` workflow checks the committed bundle is the pinned releases'
  build
- The `update-deps` workflow runs `scripts/update-deps.sh` daily. The script
  moves every bundled package to its latest release and the packages they depend
  on to the newest their ranges allow, rebuilds, and commits to main once R CMD
  check passes. It keeps one bullet in NEWS.md's development section naming the
  bundled gfa-tabix and bandage-core; what a new core changes for readers is
  written by hand before a release
- `@jbrowse` releases go in the day they come out. Others wait three days, the
  `minimumReleaseAge` in `pnpm-workspace.yaml`
- `BANDAGE_CORE=<bandage-core checkout> pnpm build` bundles that checkout's
  sources in place of the pinned release, and the banner names its commit, such
  as `11.7.3+65218ad`. The bundle comes out the same from any checkout path

### Before pushing a bundle built from a checkout

The `bundle` workflow rebuilds from the release `package.json` pins and fails on
any other bundle, so main must not get one until the core is out:

1. Release bandage-core from the commit the banner names
2. Bump `@jbrowse/bandage-core` in `package.json` to that release and run
   `pnpm install`
3. Rebuild with `pnpm build`, without `BANDAGE_CORE`, and commit the bundle

### Browser globals the bundle defines

`@gmod/tabix` and its bgzf wasm expect browser globals. `scripts/v8-host.mjs`,
the bundle's first import, defines each one when V8 lacks it:

| Global                           | Needed by                                     |
| -------------------------------- | --------------------------------------------- |
| `TextDecoder`, `TextEncoder`     | line decoding and the wasm bindings           |
| `AbortController`                | `@gmod/shared-read-cache`                     |
| `fetch`                          | the bgzf wasm, which loads from a `data:` URL |
| `performance`, `structuredClone` | timing and copying in the core                |

- `fetch` only reads `data:` URLs and throws on anything else
- R's V8 is built without ICU, so it has no `Intl` and its `toLocaleString`
  groups no digits. The core orders names with its own `compareIds`, not by
  collation, so the file defines no `Intl`. Where `toLocaleString` groups no
  digits it gives the en-US answer a browser gives for a count, so the core's
  key and readouts print 1,234,567 in R as in a browser
- The build inlines the core's wasm as base64, which `bandageBase64` in the
  bundle's banner decodes before any module runs
- The cut passes `chunkCacheIdleTimeoutMs: 0`, which stops the chunk cache from
  starting a timer, since V8 has no `setInterval`
- The build stubs `fs/promises`, which `generic-filehandle2` imports for a local
  file class nothing opens

## Haplotype rows

`scripts/build-synteny-rows.py` writes the files of a figure of haplotype rows
and `scripts/draw-synteny-rows.R` draws it, with ggjbrowse. The package contains
neither script, and no function that draws such rows from the graph:
[ADR 0001](adr/0001-haplotype-rows-come-from-an-aligner.md) has the comparison
behind that. The gallery's `kiv2_rows` and `amylase_rows` run both, so
`scripts/gallery.R` needs samtools, tabix, minimap2 and ggjbrowse's development
version to draw those. `scripts/test-synteny-rows.py` tests the first on made-up
sequence, and needs minimap2. CI does not run it, so run it after a change:

```console
scripts/test-synteny-rows.py
```

## The gallery

`scripts/gallery.R` holds each gallery figure's code, title and alt text. It
draws `vignettes/articles/gallery/*.png` from the hosted files, then writes the
site's gallery article, `vignettes/articles/gallery.Rmd`, and the README's cards
from the same list, a card for each figure marked `readme = TRUE`:

```console
Rscript scripts/gallery.R            # every figure
Rscript scripts/gallery.R c4_genes   # one figure, and the docs
Rscript scripts/gallery.R --check    # what CI runs: offline, draws nothing
```

`--check` fails when a snippet calls a function that neither R's default
packages nor the libraries the snippet loads define, or when the gallery article
or the README cards differ from what the script writes.

The Genes vignette's figures, `vignettes/genes_*.png`, come from
`Rscript scripts/genes-figures.R`, which runs the code the vignette shows on the
hosted files.

## The site

`.github/workflows/pkgdown.yaml` builds the pkgdown site on each push to main
and publishes it to the `gh-pages` branch, served at
<https://gmod.org/ggbandage/>. `Rscript -e 'pkgdown::build_site()'` builds it
into `site/`. The README links the gallery and its images by absolute URL so the
site's home page shows them; pkgdown copies images from `man/figures` and
`vignettes`.

## The syng graphs

`inst/extdata/*.syng.gfa.gz` are the gallery's region syng graphs, from
`scripts/build-syng-region.sh` and impg 0.5.0. The script cuts with R, then
fetches and builds with impg, so a box without R can run the second half from a
`<prefix>.walks` file the first half wrote.

- `<prefix>.walks` gives each walk through the region a line of sample,
  haplotype, contig, 0-based start, end and strand, 1 or 2, GRCh38's first
- impg's syng GFA splits off reverse-complemented haplotypes, so the script
  fetches each walk's sequence on GRCh38's strand, references from UCSC and
  haplotypes from their GenBank contigs
- impg leaves the queried path out of its GFA, so the script appends a copy of
  the reference as `query#0#ref` and queries that. GRCh38 comes back as a hit
- impg names paths `name:a-b:c-d`, and the script rewrites each as
  `name:(a+c)-(a+d)`

## Test fixtures

`tests/testthat/testdata/ecoli_pggb.*` and `ecoli_rgfa.*` are segment indexes of
the two test GFAs, made with gfa-to-tabix 0.12.1:

```console
gfa-to-tabix ecoli_pggb_subgraph.gfa --reference K12 -o ecoli_pggb
gfa-to-tabix ecoli_rgfa_slice.gfa.gz -o ecoli_rgfa
```

`ecoli_contig.*` is the same graph in the contig layout, made with gfa-to-tabix
1.0.0:

```console
gfa-to-tabix ecoli_pggb_subgraph.gfa --reference K12 --layout contig -o ecoli_contig
```

The walk files are format 8, made with gfa-to-tabix 5.0.0 by
`tests/testthat/testdata/build.sh <gfa-to-tabix>` from the GFAs beside them: the
pggb GFA's, the same with its two costliest paths abridged, the departures
`records.GRCh38.gfa` states (gfa-tabix's fixture of that name), haplotypes with
no step on the reference across a window, and `ownends.R.gfa` with every walk
that can be abridged abridged (gfa-tabix's fixture of that name too). Each is a
`.walks.gz` with its `.idx` directory.

`ecoli_pggb_format7.K12.walks.gz` is the pggb GFA's format 7 walk file, as
ggbandage read it before format 8, kept for the test that ggbandage refuses it
and asks for a rebuild.

`ecoli_pggb_csi.*` copies `ecoli_pggb`'s two files with a `.csi` in place of
each `.tbi`, from `tabix -C -p bed`.

`ecoli_pggb_format2.graph.bed.gz` is the pggb GFA's index in format 2, made with
gfa-to-tabix 2.0.0:

```console
gfa-to-tabix ecoli_pggb_subgraph.gfa --reference K12 -o ecoli_pggb_format2
```

## Releasing

- Check macOS with `gh workflow run macos.yaml`. A push is checked on Linux and
  Windows, and macOS once a week
- Set `Version:` in DESCRIPTION to the release, such as `0.2.0`, and rename
  NEWS.md's `# ggbandage (development version)` heading to `# ggbandage 0.2.0`
- Commit, then tag `v0.2.0` and push the tag. `release.yaml` runs R CMD check,
  builds the source tarball and publishes a GitHub release with that NEWS.md
  section as its notes
- Then set the version to `0.2.0.9000` and start a new
  `# ggbandage (development version)` section
