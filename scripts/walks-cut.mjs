import { unmatchedText } from '@jbrowse/bandage-core/abridgedKey'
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

// The reference over the region with `context` bp either side, the browser
// readers' by default, and the walks of the haplotypes asked for, every one
// when none are, as graph tables with every departure from the reference over
// the cut, which no GFA line states, and the region on the sequence the cut
// anchored to. The cut follows the browser readers'
// rules, gfa-tabix's figure preset, so a region draws the graph they draw;
// R asks for one region and waits, so the preset lifts every budget, and
// `limits` holds the cut to any of them.
// The one place that reads the reader's result
export async function walkCut({
  file,
  refName,
  start,
  end,
  haplotypes,
  context,
  unabridged = 'auto',
  links = 'walked',
  limits,
}) {
  const {
    tables: graph,
    refName: anchor,
    abridged,
  } = await new WalkFile({
    walksFilehandle: openFile(file),
    idxFilehandle: openFile(file.replace(/(?=$|[?#])/, '.idx')),
  }).getGraphForRange(refName, start, end, {
    ...CUT_PRESETS.figure,
    ...limits,
    ...(context === undefined ? {} : { context }),
    haplotypes,
    unabridged,
    links,
  })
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

// The cut's nodes, links and walks as GFA text, which drops its departures
export async function cutWalks(request) {
  const { graph, message } = await walkCut(request)
  return { gfa: graphTablesGFA(graph), message }
}
