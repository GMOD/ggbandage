import { isLoadedBackbone } from '@jbrowse/bandage-core/anchoredNodes'
import { figureData, laidOutGraph } from '@jbrowse/bandage-core/figureData'
import { parseRegion } from '@jbrowse/bandage-core/gbzCut'
import { backboneGenes } from '@jbrowse/bandage-core/genes/backboneGenes'
import {
  GAP_CAUSE_TEXT,
  NOT_LOADED_TEXT,
} from '@jbrowse/bandage-core/gfa/departures'
import {
  GRAPH_DEFAULTS,
  statedSpec as onlyStated,
} from '@jbrowse/bandage-core/grammar/defaults'
import { LINK_ACCESSORS } from '@jbrowse/bandage-core/grammar/fields'
import { graphSpecOf } from '@jbrowse/bandage-core/grammar/read'
import {
  UNIFORM_COLOR,
  compileColorScale,
  compileWidthScale,
} from '@jbrowse/bandage-core/grammar/scale'
import { SCHEMES } from '@jbrowse/bandage-core/grammar/spec'
import {
  NOT_COMPARED_TEXT,
  barEnd,
  gapStyle,
  reversedText,
  walkRowLine,
  walkRowReadout,
} from '@jbrowse/bandage-core/layout/walkRowDraw'
import {
  ribbonJoin,
  sharedRowOrder,
  walkRowBlocks,
  walkRowLinks,
} from '@jbrowse/bandage-core/layout/walkRowLinks'
import { walkRows as cutRows } from '@jbrowse/bandage-core/layout/walkRows'
import { pathOrigin } from '@jbrowse/bandage-core/pathAnchoring'
import {
  drawingBounds,
  fitTransform,
  loadGraph,
} from '@jbrowse/bandage-core/pipeline'
import { rampPieces } from '@jbrowse/bandage-core/referenceRampCss'
import {
  NOT_LOADED_COLOR,
  NOT_LOADED_FILL_COLOR,
  abgrHex,
} from '@jbrowse/bandage-core/renderer/colorBits'
import {
  graphFields,
  graphPaint,
} from '@jbrowse/bandage-core/renderer/graphPaint'
import { axisScaleOf, viewportOf } from '@jbrowse/bandage-core/viewport'

import { openIndexed } from './tabix-cut.mjs'
import { walkCut } from './walks-cut.mjs'

export { walkRowInks } from '@jbrowse/bandage-core/figureData'
export { EXON_COLOR } from '@jbrowse/bandage-core/genes/exonOutline'

const regionText = ({ refName, start, end }) => `${refName}:${start}-${end}`

// What a source holds and the region core reads it under: GFA text under the
// spec's region; a segment index's cut, which is the region already; or a
// walk file's cut as tables, which keep the departures and trimmed bp GFA
// text has no line for, under the region on the sequence the cut anchored to
async function held(source, spec) {
  return source.walks
    ? walkCut(source.walks)
    : {
        graph: source.text,
        region:
          !source.cut && spec.data?.region
            ? parseRegion(spec.data.region)
            : undefined,
      }
}

function withRegion(spec, region) {
  const { region: _, ...data } = spec.data ?? {}
  return {
    ...spec,
    data: region ? { ...data, region: regionText(region) } : data,
  }
}

// R sends NULL as {}
function geneSource({ file, index, ...rest } = {}) {
  if (index) {
    return { indexed: openIndexed(file, index), ...rest }
  }
  return rest.text === undefined ? undefined : rest
}

// A walk named in full, or every walk a prefix such as sample#haplotype
// begins, which core's walks[] does not read
function namesWalk(prefix, name) {
  return (
    name === prefix ||
    [`${prefix}#`, `${prefix}:`].some(start => name.startsWith(start))
  )
}

function namedWalks(graph, walks = []) {
  // a walk by its first piece, whose name the key labels it by
  const pieces = new Map()
  for (const { name } of graph.paths ?? []) {
    const origin = pathOrigin(name).name
    if (!pieces.has(origin)) {
      pieces.set(origin, name)
    }
  }
  const named = walks.map(walk =>
    pieces.has(pathOrigin(walk.name).name)
      ? [walk]
      : [...pieces]
          .filter(([origin]) => namesWalk(walk.name, origin))
          .map(([, name]) => ({ ...walk, name })),
  )
  return {
    walks: named.flat(),
    unmatched: walks.filter((_, i) => named[i].length === 0).map(w => w.name),
  }
}

// The width by height px pane figureData fits the drawing and its labels to,
// in layout units
function paneOf(layout, spec) {
  const pixelRows = layout.pixelRows ?? false
  const region = spec.data?.region ? parseRegion(spec.data.region) : undefined
  const width = spec.width ?? GRAPH_DEFAULTS.width
  const height = spec.height ?? GRAPH_DEFAULTS.height
  const bounds = drawingBounds(layout, {
    region: spec.frame === 'drawing' ? undefined : region,
  })
  const fit = fitTransform(bounds, width, height, pixelRows)
  return viewportOf(fit, axisScaleOf(fit.scale, pixelRows), width, height)
}

const same = (a, b) => Math.abs(a - b) < 1e-9

// What paints each node row: a lifted walk's `lane`, a `placeholder` for
// sequence not loaded, a collapsed `site`'s band, a `path`'s stripe, a `run`
// through folded sites drawn at the run's width, or the spec's node encoding,
// `node`. A reference node that a position ramp paints as pieces has a stroke
// a piece, and each row takes the `position` of its piece's middle, as core
// paints it, where nodeInfo has the node's middle
function nodeMarks(nodes, graph, spec, paint) {
  const domain = paint.positionDomain
  const byId = new Map(graph.nodes.map(node => [node.id, node]))
  const paths = spec.paths?.show === true
  const markOf = (node, i) =>
    nodes.walk[i] !== null
      ? 'lane'
      : node?.placeholder
        ? 'placeholder'
        : node?.alleleLengths
          ? 'site'
          : paths
            ? 'path'
            : node && !same(nodes.width[i], paint.width(node))
              ? 'run'
              : 'node'
  const mark = nodes.node.map((id, i) => markOf(byId.get(id), i))
  const strokes = new Map()
  nodes.node.forEach((id, i) => {
    if (mark[i] === 'node' && nodes.lifted[i]) {
      const key = `${nodes.panel[i]}\t${id}`
      const seen = strokes.get(key) ?? []
      if (!seen.includes(nodes.stroke[i])) {
        seen.push(nodes.stroke[i])
      }
      strokes.set(key, seen)
    }
  })
  const pieceOf = new Map()
  for (const [key, seen] of strokes) {
    const node = byId.get(key.slice(key.indexOf('\t') + 1))
    const pieces =
      domain && isLoadedBackbone(node)
        ? rampPieces({ start: node.stable.start, bp: node.length }, domain)
        : []
    if (pieces.length > 1 && pieces.length === seen.length) {
      const panel = key.slice(0, key.indexOf('\t'))
      seen.forEach((stroke, k) => {
        const { from, to } = pieces[k]
        pieceOf.set(
          `${panel}\t${stroke}`,
          node.stable.start + (node.length * (from + to)) / 2,
        )
      })
    }
  }
  return {
    mark,
    piece: nodes.stroke.map(
      (stroke, i) => pieceOf.get(`${nodes.panel[i]}\t${stroke}`) ?? null,
    ),
  }
}

// What paints each edge row: a lifted walk's `lane`, a `deletion`, a `run`
// through folded sites drawn at the run's width, or the spec's link encoding,
// `link`
function edgeMarks(edges, graph, paint) {
  return edges.edge.map((index, i) =>
    edges.walk[i] !== null
      ? 'lane'
      : edges.deletion[i]
        ? 'deletion'
        : same(edges.width[i], paint.linkWidth(graph.edges[index], index))
          ? 'link'
          : 'run',
  )
}

// Each link's fields that the edges table leaves out, by its index in the
// graph, from core's own accessors
function linkInfo(graph) {
  const fields = graphFields(graph)
  return {
    edge: graph.edges.map((_, i) => i),
    depth: graph.edges.map((e, i) => LINK_ACCESSORS.depth(e, i, fields)),
    skipped: graph.edges.map((e, i) => LINK_ACCESSORS.skipped(e, i, fields)),
  }
}

function shownGenes(genes, spec) {
  const names = spec.genes?.data?.names
  return spec.genes?.show === false
    ? []
    : names
      ? genes.filter(gene => names.includes(gene.name))
      : genes
}

export async function figure(source, name, given, genes) {
  const stated = graphSpecOf(given)
  const { graph: read, region } = await held(source, stated)
  const regioned = withRegion(stated, region)
  const { graph, layout } = await laidOutGraph(read, name, regioned)
  const { walks, unmatched } = namedWalks(graph, stated.walks)
  const spec = graphSpecOf({
    ...regioned,
    ...(stated.walks ? { walks } : {}),
  })
  const pins = geneSource(genes)
  const pinned = pins ? await backboneGenes(graph, pins) : { genes: [] }
  const d = figureData(graph, layout, {
    spec,
    genes: shownGenes(pinned.genes, spec),
  })
  const paint = graphPaint(d.meta.spec, graph)
  const marks = nodeMarks(d.nodes, graph, spec, paint)
  return {
    ...d,
    nodes: { ...d.nodes, mark: marks.mark, piece: marks.piece },
    edges: { ...d.edges, mark: edgeMarks(d.edges, graph, paint) },
    linkInfo: linkInfo(graph),
    fadedAlpha: paint.fadedAlpha,
    pane: paneOf(layout, spec),
    // as JSON, so R reads its lists as lists
    resolved: JSON.stringify(d.meta.spec),
    walks: JSON.stringify(walks),
    unmatched,
    unbound: pinned.unbound,
  }
}

const valueOf = v => (v === null ? undefined : v)

// Each value through a colour scale of the grammar, as core paints it, in hex
export function scaledColors(scale, values) {
  const colorOf = compileColorScale(scale)
  return values.map(v => abgrHex(colorOf(valueOf(v))))
}

// Each value through a width scale of the grammar, in px
export function scaledWidths(scale, values) {
  const widthOf = compileWidthScale(scale)
  return values.map(v => widthOf(valueOf(v)))
}

export const SCALE_INKS = { schemes: SCHEMES, uniform: UNIFORM_COLOR }

// A spec read by core, every key it does not have refused, written with only
// what differs from the defaults, as JSON
export const statedSpec = given =>
  JSON.stringify(onlyStated(graphSpecOf(given)))

function columns(records, keys) {
  return Object.fromEntries(keys.map(k => [k, records.map(r => r[k])]))
}

// cutRows' rows and runs, with ribbons joining the nodes neighbouring rows
// share and blocks lettering the stretches off the reference several rows walk
export async function walkRows(source, name, given, join) {
  const spec = graphSpecOf(given)
  const { graph: read, region } = await held(source, spec)
  const graph = loadGraph(read, name, { referencePath: spec.data?.reference })
  const cut = cutRows(graph, region, undefined, { visits: true })
  if (!cut) {
    throw new Error(
      'walk rows need a reference walk and at least one other walk (P or W lines)',
    )
  }
  const kept = spec.rows?.kept
  const picked = kept
    ? cut.rows.filter(r => kept.some(h => namesWalk(h, r.name)))
    : cut.rows
  const cutAll = [cut.reference, ...picked]
  const order =
    spec.rows?.sort === 'shared'
      ? sharedRowOrder(cutAll)
      : cutAll.map((_, i) => i)
  const all = order.map(i => cutAll[i])
  // R sends NULL as {}
  const joined = typeof join === 'number' ? join : ribbonJoin(all)

  const runs = all.flatMap((row, i) =>
    row.runs.map(run => ({
      row: i,
      start: run.start,
      bp: run.bp,
      onReference: run.onReference,
      gap: !!run.gap,
      cause: run.gap ? (run.cause ?? 'outside') : null,
      referenceStart: run.referenceStart ?? null,
      reversed: !!run.reversed,
      unloaded: !!run.unloaded,
      heldBp: run.heldBp ?? null,
    })),
  )
  const breaks = all.flatMap((row, i) =>
    (row.along?.breaks ?? []).map(b => ({ row: i, ...b })),
  )
  return {
    origin: cut.origin,
    reference: cut.reference.name,
    unmatched: (kept ?? []).filter(
      h => !cut.rows.some(r => namesWalk(h, r.name)),
    ),
    walkNames: [cut.reference, ...cut.rows].map(r => r.name),
    // the key's words, as bandage-core's walk rows key gives them: a gap
    // with no cause is a GFA's walk between two of its pieces
    causes: {
      ...GAP_CAUSE_TEXT,
      outside: gapStyle(undefined).label,
    },
    marks: { reversed: reversedText(cut.reference.label) },
    notLoaded: {
      text: NOT_LOADED_TEXT,
      fill: abgrHex(NOT_LOADED_FILL_COLOR),
      rim: abgrHex(NOT_LOADED_COLOR),
      notCompared: NOT_COMPARED_TEXT,
    },
    rows: {
      row: all.map((_, i) => i),
      name: all.map(r => r.name),
      label: all.map(r => r.label),
      sample: all.map(r => r.sample),
      bp: all.map(r => r.bp),
      end: all.map(barEnd),
      offReferenceBp: all.map(r => r.offReferenceBp),
      unloadedBp: all.map(r => r.unloadedBp ?? 0),
      linked: all.map(r => r.complete),
      stepless: all.map(r => !!r.stepless),
      placementChoice: all.map(r => !!r.placementChoice),
      contig: all.map(r => r.axis?.contig ?? null),
      contigStart: all.map(r => r.axis?.start ?? null),
      readout: all.map((r, i) =>
        walkRowReadout(r, order[i] === 0 ? undefined : cut.reference),
      ),
      line: all.map((r, i) =>
        walkRowLine(r, order[i] === 0 ? undefined : cut.reference),
      ),
    },
    runs: columns(runs, [
      'row',
      'start',
      'bp',
      'onReference',
      'gap',
      'cause',
      'referenceStart',
      'reversed',
      'unloaded',
      'heldBp',
    ]),
    breaks: columns(breaks, ['row', 'at', 'bp', 'drawn']),
    links: columns(walkRowLinks(all, joined), ['row', 'a0', 'a1', 'b0', 'b1']),
    blocks: columns(walkRowBlocks(all, joined), [
      'row',
      'start',
      'bp',
      'block',
    ]),
  }
}
