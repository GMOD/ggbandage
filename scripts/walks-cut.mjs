import { graphTablesGFA } from '@jbrowse/bandage-core/gfa/graphTables'
import {
  CUT_PRESETS,
  UnabridgedMissedError,
  WalkFile,
  hollowMessageText,
  sequenceUnreadText,
  unreadErrorText,
} from '@gmod/gfa-tabix'

import { openFile } from './tabix-cut.mjs'

export function hollowMessage({ hollow, haplotypes, unread }, region) {
  const sized = hollow.filter(walk => walk.reason === 'size')
  const haplotypeOf = name =>
    hollow.find(walk => walk.name === name)?.haplotype ?? name
  const failed = new Map(
    unread.map(({ name, error }) => [
      haplotypeOf(name),
      unreadErrorText(error),
    ]),
  )
  return [
    ...(sized.length > 0
      ? [
          hollowMessageText(
            {
              hollow: sized,
              hollowHaplotypes: new Set(sized.map(walk => walk.haplotype)).size,
              haplotypes,
            },
            region,
          ),
        ]
      : []),
    ...[...failed].map(
      ([haplotype, error]) =>
        `${sequenceUnreadText(haplotype)}${error ? ` (${error})` : ''}.`,
    ),
  ].join('\n')
}

async function cutOrMissed(cut) {
  try {
    return await cut
  } catch (error) {
    throw error instanceof UnabridgedMissedError
      ? Object.assign(new Error(error.message, { cause: error }), { name: '' })
      : error
  }
}

// The reference over the region with `context` bp either side, the browser
// readers' by default, and the walks of the haplotypes asked for, every one
// when none are, as graph tables with every departure from the reference over
// the cut, which no GFA line states, and the region on the sequence the cut
// anchored to. The cut follows the browser readers'
// rules, gfa-tabix's figure preset, so a region draws the graph they draw;
// R asks for one region and waits, so the preset lifts every budget.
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
}) {
  const {
    tables: graph,
    refName: anchor,
    abridged,
  } = await cutOrMissed(
    new WalkFile({
      walksFilehandle: openFile(file),
      idxFilehandle: openFile(file.replace(/(?=$|[?#])/, '.idx')),
    }).getGraphForRange(refName, start, end, {
      ...CUT_PRESETS.figure,
      ...(context === undefined ? {} : { context }),
      haplotypes,
      unabridged,
      links,
    }),
  )
  const { hollow, hollowHaplotypes, haplotypes: cut } = abridged
  return {
    graph,
    region: { refName: anchor, start, end },
    abridged: { hollow, hollowHaplotypes, haplotypes: cut },
    message:
      unabridged === false
        ? ''
        : hollowMessage(abridged, `${refName}:${start + 1}-${end}`),
  }
}

// The cut's nodes, links and walks as GFA text, which drops its departures
export async function cutWalks(request) {
  const { graph, message } = await walkCut(request)
  return { gfa: graphTablesGFA(graph), message }
}
