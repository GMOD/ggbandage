import {
  abridgedCountText,
  abridgedKeyText,
  bpReadout,
  hollowMarkText,
} from '@jbrowse/bandage-core/abridgedKey'
import { figureData, laidOutGraph } from '@jbrowse/bandage-core/figureData'
import { parseRegion } from '@jbrowse/bandage-core/gbzCut'
import { figureScene, shownGenes } from '@jbrowse/bandage-core/figureScene'
import { backboneGenes } from '@jbrowse/bandage-core/genes/backboneGenes'
import { genesFromText } from '@jbrowse/bandage-core/genes/geneFiles'
import { nameable } from '@jbrowse/bandage-core/genes/geneNames'
import {
  GAP_CAUSE_TEXT,
  offPathText,
} from '@jbrowse/bandage-core/gfa/departures'
import { FIT_PADDING } from '@jbrowse/bandage-core/layout/fitAssumptions'
import { nodeTableFromText } from '@jbrowse/bandage-core/nodeTable'
import { pathLegend } from '@jbrowse/bandage-core/pathColors'
import { countLanes } from '@jbrowse/bandage-core/nodeWidths'
import {
  GRAPH_DEFAULTS,
  statedSpec as onlyStated,
} from '@jbrowse/bandage-core/grammar/defaults'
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
  genesOnRow,
  onPathStripText,
  placeRowGenes,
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
import {
  drawingBounds,
  fitTransform,
  loadGraph,
} from '@jbrowse/bandage-core/pipeline'
import {
  NOT_LOADED_COLOR,
  NOT_LOADED_FILL_COLOR,
  abgrHex,
} from '@jbrowse/bandage-core/renderer/colorBits'
import { keyReferenceName } from '@jbrowse/bandage-core/reference'
import { pathPaletteOf } from '@jbrowse/bandage-core/renderer/GeometryBuilder'
import { graphPaint } from '@jbrowse/bandage-core/renderer/graphPaint'
import { axisScaleOf, viewportOf } from '@jbrowse/bandage-core/viewport'

import { openIndexed } from './tabix-cut.mjs'
import { walkCut } from './walks-cut.mjs'

export { walkRowInks } from '@jbrowse/bandage-core/figureData'
export {
  EXON_COLOR,
  EXON_LINE_PX,
} from '@jbrowse/bandage-core/genes/exonOutline'

const regionText = ({ refName, start, end }) => `${refName}:${start}-${end}`

// What a source holds and the region core reads it under: GFA text under the
// spec's region; a segment index's cut, which is the region already; or a
// walk file's cut as tables, which keep the departures and trimmed bp GFA
// text has no line for, under the region on the sequence the cut anchored to
async function held(source, spec) {
  return source.walks
    ? walkCut(source.walks)
    : {
        message: '',
        graph: source.text,
        region:
          spec.data?.format?.type !== 'tabix' && spec.data?.region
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

// A row named in full, or every row a prefix such as sample#haplotype begins
function namesWalk(prefix, name) {
  return (
    name === prefix ||
    [`${prefix}#`, `${prefix}:`].some(start => name.startsWith(start))
  )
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

// A row layout keeps y in px, so with no height stated its pane is as tall as
// its rows need, as bandage-figure sizes it: the rows, the padding and what a
// band of lifted lanes reaches past it, no less than 160 px and no more than
// the grammar's default height. A faceted drawing keeps the default
const LEAST_HEIGHT = 160
function rowsHeight(layout, spec, scene) {
  if (!layout.pixelRows || spec.height !== undefined || spec.facet) {
    return undefined
  }
  const { bounds, lift } = scene()
  const reach = Math.max(
    0,
    (countLanes(lift?.walks ?? [])?.band ?? 0) - FIT_PADDING,
  )
  return Math.max(
    LEAST_HEIGHT,
    Math.min(
      GRAPH_DEFAULTS.height,
      Math.ceil(bounds.h + 2 * (FIT_PADDING + reach)),
    ),
  )
}

// The key's entry for each path `paths.show` stripes, its name as the key
// writes it and the stripe's colour, as bandage-figure's key lists them
function pathKey(graph, spec, scene) {
  if (spec.paths?.show !== true || !scene().drawPaths) {
    return []
  }
  const { pathColorByIndex, pathIndexByName } = pathPaletteOf(graph)
  return pathLegend(graph.paths ?? []).map(({ name, label }, i) => ({
    text: label,
    color: abgrHex(pathColorByIndex[pathIndexByName.get(name) ?? i] ?? 0),
  }))
}

// R sends NULL as {}
const tableOf = nodes =>
  typeof nodes === 'string' ? nodeTableFromText(nodes) : undefined

export async function figure(source, name, given, genes, nodes) {
  const stated = graphSpecOf(given)
  const { graph: read, region, abridged, message } = await held(source, stated)
  const placed = withRegion(stated, region)
  const { graph, layout } = await laidOutGraph(
    read,
    name,
    placed,
    tableOf(nodes),
  )
  const pins = geneSource(genes)
  const pinned = pins ? await backboneGenes(graph, pins) : { genes: [] }
  const drawn = { genes: pinned.genes, abridged }
  let made
  const scene = () =>
    (made ??= figureScene(graph, layout, { spec: placed, ...drawn }))
  const height = rowsHeight(layout, placed, scene)
  const spec = height === undefined ? placed : { ...placed, height }
  const d = figureData(graph, layout, { spec, ...drawn })
  return {
    ...d,
    pathKey: columns(pathKey(graph, placed, scene), ['text', 'color']),
    message,
    fadedAlpha: graphPaint(d.meta.spec, graph).fadedAlpha,
    pane: paneOf(layout, spec),
    // as JSON, so R reads its lists as lists
    resolved: JSON.stringify(d.meta.spec),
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

// A gene file's features as they lie on their sequences, as core reads them
export function geneFeatures(text, format) {
  return columns(genesFromText(text, format), [
    'name',
    'refName',
    'start',
    'end',
    'strand',
  ])
}

// cutRows' rows and runs, with ribbons joining the nodes neighbouring rows
// share and blocks lettering the stretches off the reference several rows walk
export async function walkRows(source, name, given, join, genes) {
  const spec = graphSpecOf(given)
  const { graph: read, region, abridged, message } = await held(source, spec)
  const graph = loadGraph(read, name, { referencePath: spec.data?.reference })
  const cut = cutRows(graph, region, undefined, { visits: true })
  const reference = keyReferenceName(graph, region)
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
  const hollowMarks = all.flatMap((row, i) =>
    row.runs
      .filter(run => run.unloaded)
      .map(run => ({
        row: i,
        start: run.start,
        bp: run.bp,
        text: hollowMarkText(run.bp),
        short: bpReadout(run.bp),
      })),
  )
  const breaks = all.flatMap((row, i) =>
    (row.along?.breaks ?? []).map(b => ({ row: i, ...b })),
  )
  const pins = geneSource(genes)
  const pinned = pins ? await backboneGenes(graph, pins) : { genes: [] }
  const shown = shownGenes(pinned.genes, spec)
  const placed =
    placeRowGenes(
      [cut.reference],
      new Map([[cut.reference.name, genesOnRow(cut.reference, shown)]]),
    ).get(cut.reference.name) ?? []
  const named = new Set(nameable(placed, g => g.name))
  const referenceRow = order.indexOf(0)
  const rowGenes = placed.map(g => ({
    row: referenceRow,
    gene: g.name,
    start: g.start,
    bp: g.end - g.start,
    label: named.has(g) ? g.name : null,
  }))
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
    marks: {
      reversed: reversedText(reference),
      offReference: offPathText(reference),
      onPathStrip: onPathStripText(reference),
    },
    message,
    abridgedKey: {
      label: abridgedKeyText(abridged, 'print'),
      count: abridgedCountText(abridged),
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
    hollowMarks: columns(hollowMarks, ['row', 'start', 'bp', 'text', 'short']),
    genes: columns(rowGenes, ['row', 'gene', 'start', 'bp', 'label']),
    unbound: pinned.unbound,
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
