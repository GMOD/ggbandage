import { figureData, laidOutGraph } from '@jbrowse/bandage-core/figureData'
import { parseRegion } from '@jbrowse/bandage-core/gbzCut'
import { figureScene } from '@jbrowse/bandage-core/figureScene'
import { backboneGenes } from '@jbrowse/bandage-core/genes/backboneGenes'
import { genesFromText } from '@jbrowse/bandage-core/genes/geneFiles'
import { nodeTableFromText } from '@jbrowse/bandage-core/nodeTable'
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
import { drawingBounds, fitTransform } from '@jbrowse/bandage-core/pipeline'
import { abgrHex } from '@jbrowse/bandage-core/renderer/colorBits'
import { isReferenceWalk, pathWalk } from '@jbrowse/bandage-core/pathAnchoring'
import { graphPaint } from '@jbrowse/bandage-core/renderer/graphPaint'
import { axisScaleOf, viewportOf } from '@jbrowse/bandage-core/viewport'

import { openIndexed } from './tabix-cut.mjs'
import { foldedCut, walkCut } from './walks-cut.mjs'

export { SKIP_DOT_GAP_PX } from '@jbrowse/bandage-core/grammar/channels'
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

// A source as `held` gives it, or a walk file's region folded as it is read,
// where the spec draws nothing a fold lacks
async function heldFolded(source, spec) {
  const folded = source.walks ? await foldedCut(source.walks, spec) : undefined
  return folded ?? held(source, spec)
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

// A gene file of the haplotypes' own contigs: each gene with `refName` the walk
// it is on, whose contig the file names in full, sample#haplotype#contig, or
// alone where one walk has a contig of that name: strains assembled to
// chromosomes each have a chrI. `missed` holds the file's sequences where none
// is a walk of the cut, and `shared` those that are the contig of several
function haplotypeGenes(graph, { text, format } = {}) {
  if (text === undefined) {
    return { genes: [] }
  }
  const walks = new Set(
    (graph.paths ?? [])
      .map(path => pathWalk(graph.pathVisits, path))
      .filter(walk => !isReferenceWalk(graph, walk)),
  )
  const byContig = new Map()
  for (const walk of walks) {
    const parts = walk.split('#').slice(2)
    const contig = parts.length > 0 ? parts.join('#') : walk
    byContig.set(contig, [...(byContig.get(contig) ?? []), walk])
  }
  const walksOf = name =>
    walks.has(name) ? [name] : (byContig.get(name) ?? [])
  const read = genesFromText(text, format)
  const names = [...new Set(read.map(g => g.refName))]
  return {
    genes: read.flatMap(g => {
      const [walk, another] = walksOf(g.refName)
      return walk === undefined || another ? [] : [{ ...g, refName: walk }]
    }),
    missed: names.every(name => walksOf(name).length === 0) ? names : undefined,
    shared: names.filter(name => walksOf(name).length > 1),
  }
}

// Those genes where core can pin them. A node off the reference is anchored on
// one haplotype's contig, which need not be the gene's, so each gene moves to
// the contig most of its own nodes are anchored on. `onReference` names the
// genes with under half their bp off the reference, which are left to the
// reference's own gene file
function pinnedHaplotypeGenes(graph, genes) {
  const visits = graph.pathVisits
  const byWalk = new Map()
  for (const gene of visits ? genes : []) {
    const walk = visits.pathIndex(gene.refName)
    byWalk.set(walk, [...(byWalk.get(walk) ?? []), gene])
  }
  const found = new Map(genes.map(g => [g, { bp: 0, contigs: new Map() }]))
  for (const node of graph.nodes) {
    const slot = visits?.slot(node.name) ?? -1
    if (slot < 0 || !node.stable) {
      continue
    }
    const { refName, start: anchor, rank, strand } = node.stable
    for (let i = visits.offsets[slot]; i < visits.offsets[slot + 1]; i++) {
      const from = visits.start[i]
      for (const gene of byWalk.get(visits.path[i]) ?? []) {
        const a = Math.max(gene.start, from)
        const b = Math.min(gene.end, from + node.length)
        if (b <= a) {
          continue
        }
        const known = found.get(gene)
        known.bp += b - a
        if (rank === 0) {
          continue
        }
        // a stretch of the walk's pass as the anchor's contig counts it
        const turned = (visits.strand(i) === '-') !== (strand === '-')
        const moved = (s, e) =>
          turned
            ? {
                start: anchor + from + node.length - e,
                end: anchor + from + node.length - s,
              }
            : { start: anchor + s - from, end: anchor + e - from }
        const at = known.contigs.get(refName) ?? { bp: 0, spans: [], exons: [] }
        known.contigs.set(refName, at)
        at.bp += b - a
        at.spans.push(moved(a, b))
        for (const exon of gene.exons) {
          const s = Math.max(exon.start, a)
          const e = Math.min(exon.end, b)
          if (e > s) {
            at.exons.push(moved(s, e))
          }
        }
      }
    }
  }
  const pinned = []
  const onReference = []
  for (const [gene, { bp, contigs }] of found) {
    const off = [...contigs.values()].reduce((sum, c) => sum + c.bp, 0)
    if (bp > 0 && off < bp / 2) {
      onReference.push(gene.name)
    } else if (off > 0) {
      const [refName, { spans, exons }] = [...contigs].toSorted(
        (x, y) => y[1].bp - x[1].bp,
      )[0]
      pinned.push({
        ...gene,
        refName,
        start: Math.min(...spans.map(s => s.start)),
        end: Math.max(...spans.map(s => s.end)),
        exons: exons.toSorted((x, y) => x.start - y.start),
      })
    }
  }
  return { genes: pinned, onReference }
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

// With no height stated the pane is as tall as the drawing needs at the
// width it is fit to, as bandage-figure sizes it: a row layout's rows, a force
// layout's own shape, no less than 160 px and no more than the grammar's
// default height. A faceted drawing keeps the default
function fittedHeight(spec, scene) {
  return spec.height !== undefined || spec.facet
    ? undefined
    : scene().fittedHeight(
        spec.width ?? GRAPH_DEFAULTS.width,
        GRAPH_DEFAULTS.height,
      )
}

// R sends NULL as {}
const tableOf = nodes =>
  typeof nodes === 'string' ? nodeTableFromText(nodes) : undefined

export async function figure(source, name, given, genes, nodes, ownGenes) {
  const stated = graphSpecOf(given)
  const {
    graph: read,
    region,
    abridged,
    message,
  } = await heldFolded(source, stated)
  const placed = withRegion(stated, region)
  const { graph, layout } = await laidOutGraph(
    read,
    name,
    placed,
    tableOf(nodes),
  )
  const pins = geneSource(genes)
  const pinned = pins ? await backboneGenes(graph, pins) : { genes: [] }
  const haplotypes = haplotypeGenes(graph, ownGenes ?? undefined)
  const own = pinnedHaplotypeGenes(graph, haplotypes.genes)
  const drawn = { genes: [...pinned.genes, ...own.genes], abridged }
  let made
  const scene = () =>
    (made ??= figureScene(graph, layout, { spec: placed, ...drawn }))
  const height = fittedHeight(placed, scene)
  const spec = height === undefined ? placed : { ...placed, height }
  const d = figureData(graph, layout, { spec, ...drawn })
  return {
    ...d,
    message,
    fadedAlpha: graphPaint(d.meta.spec, graph).fadedAlpha,
    pane: paneOf(layout, spec),
    // as JSON, so R reads its lists as lists
    resolved: JSON.stringify(d.meta.spec),
    unbound: pinned.unbound,
    haplotypeGenes: {
      missed: haplotypes.missed,
      shared: haplotypes.shared,
      onReference: own.onReference,
    },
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
