import { unmatchedText } from '@jbrowse/bandage-core/abridgedKey'
import { foldedWalks } from '@jbrowse/bandage-core/foldedWalks'
import { graphTablesGFA } from '@jbrowse/bandage-core/gfa/graphTables'
import {
  CUT_PRESETS,
  WalkFile,
  hollowByHaplotype,
  missedWalks,
} from '@gmod/gfa-tabix'
import {
  hollowMessageText,
  missedErrorText,
  sequenceUnreadText,
  unreadErrorText,
} from '@gmod/gfa-tabix/text'

import { openFile } from './tabix-cut.mjs'

function couldNotBeReadText({ haplotype, walks }) {
  const why = unreadErrorText(
    walks.find(walk => walk.error !== undefined)?.error,
  )
  return `${sequenceUnreadText(haplotype)}${why === '' ? '' : ` (${why})`}.`
}

// What `unabridged` left length only, in the reader's words for print, with
// a sentence for each haplotype whose sequence could not be read
export function lengthOnlyMessage(abridged, region) {
  const held = hollowByHaplotype(abridged)
  return [
    ...(held.length > 0 ? [hollowMessageText(abridged, region)] : []),
    ...held.filter(({ status }) => status === 'failed').map(couldNotBeReadText),
  ].join('\n')
}

// A figure draws what it was asked for or fails: the reader returns a cut
// whether or not it read the haplotypes `unabridged` names
function refusal(abridged, region) {
  return (
    unmatchedText(abridged, 'print', region) ??
    (missedWalks(abridged).length > 0 ? missedErrorText(abridged) : undefined)
  )
}

// Whether the haplotypes not named are read in full where they fit, so one
// left length only is worth a message
const fills = unabridged => unabridged === 'auto' || Array.isArray(unabridged)

const openWalks = file =>
  new WalkFile({
    walksFilehandle: openFile(file),
    idxFilehandle: openFile(file.replace(/(?=$|[?#])/, '.idx')),
  })

// What a read gives a figure beside its graph, or its error where it missed a
// haplotype the request names
function readAs(graph, anchor, abridged, { refName, start, end, unabridged }) {
  const region = `${refName}:${start + 1}-${end}`
  const refused = refusal(abridged, region)
  if (refused !== undefined) {
    throw Object.assign(new Error(refused), { name: '' })
  }
  return {
    graph,
    region: { refName: anchor, start, end },
    abridged: { walks: abridged.walks, haplotypes: abridged.haplotypes },
    message: fills(unabridged) ? lengthOnlyMessage(abridged, region) : '',
  }
}

// The reference over the region with `context` bp either side, the browser
// readers' by default, and the walks of the haplotypes asked for, every one
// when none are, as graph tables with every departure from the reference over
// the cut, which no GFA line states, and the region on the sequence the cut
// anchored to. The cut follows the browser readers'
// rules, gfa-tabix's figure preset, so a region draws the graph they draw;
// R asks for one region and waits, so the preset lifts every budget, and
// `limits` holds the cut to any of them.
export async function walkCut(request) {
  const {
    file,
    refName,
    start,
    end,
    haplotypes,
    context,
    unabridged = 'auto',
    links = 'walked',
    limits,
  } = request
  const {
    tables,
    refName: anchor,
    abridged,
  } = await openWalks(file).getGraphForRange(refName, start, end, {
    ...CUT_PRESETS.figure,
    ...limits,
    ...(context === undefined ? {} : { context }),
    haplotypes,
    unabridged,
    links,
  })
  return readAs(tables, anchor, abridged, { ...request, unabridged })
}

// The region as `walkCut` gives it, its walks read as runs and folded as `spec`
// folds them, in seconds where a cut of megabases takes minutes or more memory
// than V8 has. Undefined where the spec draws what runs lack. R asks for one
// region and waits, so no count of stretches sends it to the cut
export async function foldedCut(request, spec) {
  const { file, limits, unabridged = 'auto' } = request
  const read = limits
    ? undefined
    : await foldedWalks(openWalks(file), spec, { maxStretches: Infinity })
  return (
    read &&
    readAs(read.source, read.abridged.region.refName, read.abridged, {
      ...request,
      unabridged,
    })
  )
}

// The cut's nodes, links and walks as GFA text, which drops its departures
export async function cutWalks(request) {
  const { graph, message } = await walkCut(request)
  return { gfa: graphTablesGFA(graph), message }
}
