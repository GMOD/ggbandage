import { graphTablesGFA } from '@jbrowse/bandage-core/gfa/graphTables'
import { CUT_PRESETS, WalkFile } from '@gmod/gfa-tabix'

import { openFile } from './tabix-cut.mjs'

// The reference over the region with `context` bp either side, the browser
// readers' by default, and the walks of the haplotypes asked for, every one
// when none are, as graph tables with every departure from the reference over
// the cut, which no GFA line states, and the region on the sequence the cut
// anchored to. The cut follows the browser readers'
// rules, gfa-tabix's figure preset, so a region draws the graph they draw;
// R asks for one region and waits, so the preset lifts every budget, and this
// cut reads every abridged walk in full.
export async function walkCut({
  file,
  refName,
  start,
  end,
  haplotypes,
  context,
  links = 'walked',
}) {
  const { tables: graph, refName: anchor } = await new WalkFile({
    walksFilehandle: openFile(file),
    idxFilehandle: openFile(file.replace(/(?=$|[?#])/, '.idx')),
  }).getGraphForRange(refName, start, end, {
    ...CUT_PRESETS.figure,
    ...(context === undefined ? {} : { context }),
    haplotypes,
    expand: () => true,
    links,
  })
  return { graph, region: { refName: anchor, start, end } }
}

// The cut's nodes, links and walks as GFA text, which drops its departures
export async function cutWalks(request) {
  return graphTablesGFA((await walkCut(request)).graph)
}
