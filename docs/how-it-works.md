# How it works

ggbandage runs the same JavaScript as
[BandageJS](https://github.com/GMOD/BandageJS) and the JBrowse graph genome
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
nodes, edges, walks and labels as tables, which R turns into data frames for
the `geom_bandage_*()` layers.

[Developing](developing.md) covers the readers, the bundle and how to rebuild
it.
