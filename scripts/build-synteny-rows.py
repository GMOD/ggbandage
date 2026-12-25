#!/usr/bin/env python3
"""Alignments and repeats for a figure of haplotype rows, from a region of the HPRC walk file:

  build-synteny-rows.py chr6:160,600,001-160,665,000 kiv2 HG00097#1,HG00133#2

Rows stack in the order given, GRCh38 first. Writes into the directory <prefix>:
  rows.tsv      each row's contig, stretch, and its tandem repeat, where it has one
  ribbons.paf   each row joined to the row above, for ggjbrowse's jbrowse_multiway(). Tag rp says how sure a join is:
                  one      the two stretches match each other best, on both rows
                  several  another place on either row matches as well, within CLOSE; the best-scoring one is drawn
                  array    the repeats of a tandem array, whose copies cannot be told apart, joined as a whole
  <row>.genes.bed     each copy of a GRCh38 gene on the row, with its exons, found by aligning the gene's transcript to the
                  row's own sequence. It takes a gene's name where that gene fits it best by NAMED_BY bases or more, and
                  else the start the names of those that fit alike share: AMY1 for AMY1A, AMY1B and AMY1C. One with
                  less than GENE_COVER of the transcript differs, as `HP differs`, and one with under HALF is a part, as
                  `AMY2 part`. One under GENE_ID is like a gene, and is named for all of the region's genes that align
                  there, as `HLA-DRB-like`. A gene that runs past the region is held to its part inside. The score is
                  the per mille of the whole transcript the copy has
  <row>.repeats.bed   each repeat of the array, named for its kind: those KIND or more identical to one example

A stretch of either row is joined once at most, by a match of MIN_BP or more at MIN_ID or more, and only where neither row
has a better match for it elsewhere: a gene the row above lacks is joined to nothing, not to the gene most like it there.
A scrap under BIN that other joins leave over is joined to nothing.
A row has to start and end where the region does on GRCh38, with none of the region's sequence further along its contig.
Rows that do not are refused, since a stretch cut short reads as a deletion: a wider region usually has them whole.
Genes come from RefSeq, or the bgzipped GFF3 that GENES names; those with no name but a LOC or LINC number are left out.
Needs Rscript with ggbandage, samtools, tabix, minimap2.
"""
import collections, csv, functools, io, itertools, json, os, re, subprocess, sys, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor

WALKS = 'https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz'
INDEX = 'https://raw.githubusercontent.com/human-pangenomics/hprc_intermediate_assembly/main/data_tables/assemblies_release2_v1.0.index.csv'
GENES = 'https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz'
MIN_BP, MIN_ID = 2000, 0.95   # an alignment drawn
FLANK, EDGE = 50000, 3000      # read past each end of a row, and compared at each end, to see that a row is whole
SPLIT = 100                   # an indel this long cuts a ribbon, so none covers sequence the other row lacks
BIN = 1000                    # the stretch a rival match is looked for in
CLOSE = 0.002                 # identity within this of the best is as good a match
POOR_BY = 100                 # bases short of MIN_ID that a stretch inside an alignment is left out for
BETTER_BY = 10                # bases past CLOSE that another place fits a stretch better by, to be its match instead
SURE_BP = 5000                # how far a match has to be the best alone, amid others as good, to be called so
KIND = 0.98                   # identity to a kind's example that makes a repeat one of it
GENE_ID, LIKE_ID = 0.95, 0.85      # identity of what aligns, for a copy of a gene, and for one like it
GENE_COVER, HALF = 0.95, 0.5       # of a transcript's bases, for a whole copy, and for more than a part
PART_COVER, PART_BP = 0.25, 200    # and for a part of one, both
EXON_BP = 40                       # transcript bases missing in one stretch are an exon's, not differences
INTRON = 10000                     # an intron this much past 1.5 times a gene's longest is not taken for one of its own
NAMED_BY = 5                       # bases a gene fits a copy better by than any other, to name it
WRONG = 4                          # matching bases that one which differs outweighs, to say which gene a copy is of
MIN_PERIOD, MIN_COPIES, K = 500, 3, 31
APART = ('-r', '1000,1000')        # minimap2 else chains past a copy that one row lacks, and does not say it is there
UNIT_COVER = 0.75                  # of a repeat that its neighbour in an array matches, at MIN_ID
flip = lambda s: s[::-1].translate(str.maketrans('ACGTN', 'TGCAN'))

# before, after: the contig past each end. common: on GRCh38, where in all three RepeatMasker has a repeat found all over the genome
Row = collections.namedtuple('Row', 'hap contig start end bases before after common', defaults=('', '', ()))
# pieces: (upper from, to, lower from, to, matches). bins and above: the bases the same and not in each BIN of the lower row and of the upper
Hit = collections.namedtuple('Hit', 'score strand pieces bins above')


# ---- rows

def spans(region, haps):
    """Each haplotype's stretch over the region, by its walk. Pieces in a row on one contig, under FLANK apart, are one stretch, as
    the assembly has what the graph leaves out between them. Any other pieces are refused"""
    r = 'a <- commandArgs(TRUE); cat(ggbandage::bandage_gfa(a[1], a[2], haplotypes = strsplit(a[3], ",")[[1]], unabridged = "none", context = 0))'
    gfa = subprocess.run(['Rscript', '-e', os.environ.get('GGBANDAGE_LOAD', '') + r, WALKS, region, ','.join(haps)], capture_output=True, text=True)
    if gfa.returncode: sys.exit(gfa.stderr)
    found = collections.defaultdict(list)
    for l in gfa.stdout.split('\n'):
        if l.startswith('W\t'):
            f = l.split('\t'); found[f'{f[1]}#{f[2]}'].append((f[3], int(f[4]), int(f[5]), f[6].count('<') > f[6].count('>')))
    out = []
    for hap in ['GRCh38#0'] + haps:
        found[hap] = joined(found[hap])
        if len(found[hap]) != 1: sys.exit(f'{hap}: {len(found[hap])} pieces over {region}, where a row is one stretch of one contig')
        out.append((hap, *found[hap][0]))
    return out

def joined(pieces):
    out = []
    for contig, start, end, back in sorted(pieces):
        if out and out[-1][0] == contig and out[-1][3] == back and 0 <= start - out[-1][2] < FLANK: out[-1] = (contig, out[-1][1], end, back)
        else: out.append((contig, start, end, back))
    return out

def bases(row, index, tmp):
    hap, contig, start, end, reverse = row
    if hap.startswith('GRCh38'):
        a = max(0, start - FLANK)
        url = f'https://api.genome.ucsc.edu/getData/sequence?genome=hg38;chrom={contig};start={a};end={end + FLANK}'
        try: read = json.load(urllib.request.urlopen(url, timeout=60))['dna']
        except urllib.error.HTTPError: read = json.load(urllib.request.urlopen(url.replace(f'end={end + FLANK}', f'end={end}'), timeout=60))['dna']   # past the chromosome's end
    else:
        fa = index[hap].replace('s3://human-pangenomics/', 'https://s3-us-west-2.amazonaws.com/human-pangenomics/')
        cwd = f'{tmp}/{hap}'; os.makedirs(cwd, exist_ok=True)   # samtools leaves the index it fetched where it runs
        a = max(0, start - FLANK)
        run = subprocess.run(['samtools', 'faidx', fa, f'{hap}#{contig}:{a + 1}-{end + FLANK}'], cwd=cwd, capture_output=True, text=True)
        read = ''.join(run.stdout.split('\n')[1:])
    common = [m.span() for m in re.finditer('[acgt]+', read)] if hap.startswith('GRCh38') else ()
    read = read.upper(); before, seq, after = read[:start - a], read[start - a:end - a], read[end - a:]
    if len(seq) != end - start: sys.exit(f'{hap}: read {len(seq)} of {end - start} bases')
    if 'N' * 10 in seq: sys.exit(f'{hap}: a gap in the assembly here can hide sequence')
    if reverse: sys.exit(f'{hap}: its contig runs against GRCh38 here, which this script does not draw yet')
    return Row(hap, contig, start, end, seq, before, after, common)

def records(tmp, name, seqs):
    with open(f'{tmp}/{name}.fa', 'w') as f: f.writelines(f'>{n}\n{seq}\n' for n, seq in seqs)
    return f'{tmp}/{name}.fa'

def fasta(tmp, name, seq): return records(tmp, name, [(name, seq)])

def alikeness(cigar):
    """The identity of what aligns, where one row's further SPLIT bases or more are not differences"""
    same = sum(n for n, o in cigar if o == '='); return same / (same + sum(n for n, o in cigar if o == 'X' or n < SPLIT and o in 'ID'))

def cut_short(reference, whole, row, tmp):
    """Why a row is not the region from end to end, if it is not. `whole` is a file of GRCh38's row with the flanks"""
    why = []
    for end, at in (('start', slice(None, EDGE)), ('end', slice(-EDGE, None))):
        a, b = reference.bases[at], row.bases[at]; near = lambda f: max(int(f[2]), int(f[7])) if end == 'start' else max(len(b) - int(f[3]), len(a) - int(f[8]))
        found = minimap(fasta(tmp, f'{row.hap}.edge.upper', a), fasta(tmp, f'{row.hap}.edge.lower', b))
        if not any(f[4] == '+' and int(f[9]) >= EDGE / 6 and alikeness(cigar) >= 0.9 and near(f) <= EDGE / 3 for f, _, cigar in found): why.append(f"does not {end} where the region does")
    lo, hi = len(reference.before), len(reference.before) + len(reference.bases)
    for side, seq in (('before its start', row.before), ('past its end', row.after)):
        if len(seq) < MIN_BP: continue
        inside = 0
        for f, _, cigar in minimap(whole, fasta(tmp, f'{row.hap}.flank', seq), '--secondary=no', *APART):
            if alikeness(cigar) < MIN_ID: continue
            at = int(f[7])
            for n, o in cigar:
                if o in '=X': inside += sum(e - s for s, e in less([(max(lo, at), min(hi, at + n))], reference.common) if s < e)
                at += n * (o != 'I')
        if inside >= MIN_BP / 2: why.append(f"has {inside:,} bp or more of the region's sequence again {side}")
    return why


# ---- alignments of a lower row to the upper

def minimap(target, query, *extra):
    out = subprocess.run(['minimap2', '-t', '2', '-c', '--eqx', '-x', 'asm20', *extra, target, query], capture_output=True, text=True, check=True).stdout
    for l in out.splitlines():
        f = l.split('\t'); tags = dict((t[:2], t[5:]) for t in f[12:])
        yield f, int(tags['AS']), [(int(n), o) for n, o in re.findall(r'(\d+)([=XID])', tags['cg'])]

def hits(target, query, offset=0):
    for f, score, cigar in itertools.chain(minimap(target, query, '-P'), minimap(target, query, '-P', *APART)):
        same = sum(n for n, o in cigar if o == '='); diff = sum(n for n, o in cigar if o == 'X' or n < SPLIT and o in 'ID')
        if same + diff < MIN_BP or same / (same + diff) < MIN_ID: continue
        up, back = int(f[7]), f[4] == '-'; lo = offset + int(f[3] if back else f[2]); way = -1 if back else 1
        pieces, bins, above, at, match = [], collections.defaultdict(lambda: [0, 0]), collections.defaultdict(lambda: [0, 0]), (up, lo), 0
        def close():
            if up - at[0] >= SPLIT: pieces.append((at[0], up, min(at[1], lo), max(at[1], lo), match))
        for n, o in cigar:
            if o in '=X':
                for held, (a, b) in ((bins, sorted((lo, lo + way * n))), (above, (up, up + n))):
                    while a < b:
                        e = min(b, (a // BIN + 1) * BIN); held[a // BIN][o == 'X'] += e - a; a = e
                up += n; lo += way * n; match += n * (o == '=')
            else:
                if n >= SPLIT: close()
                else: bins[lo // BIN][1] += 1; above[up // BIN][1] += 1   # one difference, however many bases
                if o == 'D': up += n
                else: lo += way * n
                if n >= SPLIT: at, match = (up, lo), 0
        close(); yield Hit(score, f[4], pieces, dict(bins), dict(above))

def across(piece, strand, x, up=False):
    """A place on the lower row carried along a piece to the upper, or with `up` the other way"""
    a, b, c, d, _ = piece
    if up: a, b, c, d = c, d, a, b
    return a + round((x - c) / (d - c) * (b - a)) if strand == '+' else b - round((x - c) / (d - c) * (b - a))

def less(spans, holes):
    """The spans with the holes cut out of them"""
    for x, y in holes: spans = [t for s, e in spans for t in ((s, min(e, x)), (max(s, y), e)) if t[0] < t[1]]
    return spans

def rivals(found, up):
    """For each match, and each BIN of one row under it, how the row's other matches there compare: {bin: identity less its own}"""
    side = 3 if not up else 4; frame = (2, 3) if not up else (0, 1)
    identity = [{b: s / (s + d) for b, (s, d) in h[side].items() if s + d >= BIN / 2} for h in found]
    def place(h, x): return next((across(p, h.strand, x, up) for p in h.pieces if p[frame[0]] <= x < p[frame[1]]), None)
    places = [{b: [place(h, b * BIN + BIN * q // 4) for q in (2, 1, 3)] for b in ids} for h, ids in zip(found, identity)]
    at = collections.defaultdict(list)
    for i, ids in enumerate(identity):
        for b in ids: at[b].append(i)
    out = []
    for n, ids in enumerate(identity):
        mine = collections.defaultdict(dict)
        for b, own in ids.items():
            for i in at[b]:
                apart = next((abs(x - y) for x, y in zip(places[n][b], places[i][b]) if x is not None and y is not None), 0)
                if i != n and apart > BIN: mine[i][b] = identity[i][b] - own
        out.append(mine)
    return out

def stretches(gains, least):
    """The runs of bins whose gains, in bases, come to `least` or more"""
    out, run, best, start, end, last = [], 0, 0, None, None, None
    for b in sorted(gains) + [None]:
        gain = 0 if b is None else gains[b]
        if run and (b is None or b != last + 1 or run + gain <= 0 or run + gain < best - least):
            if best >= least: out.append((start * BIN, (end + 1) * BIN))
            run = best = 0
        if b is None: break
        if gain > 0 or run:
            if not run: start = b
            run += gain
            if run > best: best, end = run, b
        last = b
    return out

def beaten(mine):
    """The stretches where another match is better than this one by BETTER_BY bases or more past CLOSE"""
    return [t for gains in mine.values() for t in stretches({b: (gain - CLOSE) * BIN for b, gain in gains.items()}, BETTER_BY)]

def poor(bins):
    """The stretches of an alignment too unlike to draw, though as a whole it is not"""
    return stretches({b: (MIN_ID - s / (s + d)) * BIN for b, (s, d) in bins.items() if s + d >= BIN / 2}, POOR_BY)

def tiles(upper, lower, tmp, shut_up=(), shut=()):
    """The stretches of the two rows that match each other best, and whether another place matches as well. The spans `shut_up`
    of the upper row and `shut` of the lower are left out"""
    hide = lambda row, spans: row._replace(bases=functools.reduce(lambda seq, t: seq[:t[0]] + 'N' * (t[1] - t[0]) + seq[t[1]:], spans, row.bases))
    upper, lower = hide(upper, shut_up), hide(lower, shut)
    tag = f'{upper.hap}.{lower.hap}'; target = fasta(tmp, f'{tag}.upper', upper.bases)
    found = list(hits(target, fasta(tmp, f'{tag}.lower', lower.bases)))
    # minimap2 can chain across a stretch and leave it out, though it matches: align what is left by itself
    left = less([(0, len(lower.bases))], [p[2:4] for h in found for p in h.pieces] + list(shut))
    found += [h for s, e in left if e - s >= MIN_BP for h in hits(target, fasta(tmp, f'{tag}.left', lower.bases[s:e]), s)]
    found.sort(key=lambda h: -h.score); below, above = rivals(found, False), rivals(found, True)
    taken, held, drawn = list(shut), list(shut_up), []   # of the lower row, and of the upper
    for n, h in enumerate(found):
        worse, worse_up = beaten(below[n]) + poor(h.bins), beaten(above[n]); mine = []
        alike = {b for r in below[n].values() for b, gain in r.items() if gain >= -CLOSE}; alike_up = {b for r in above[n].values() for b, gain in r.items() if gain >= -CLOSE}
        for p in h.pieces:
            a, b, c, d, m = p
            clear = less([(a, b)], held + worse_up); clear = [tuple(sorted((across(p, h.strand, x, True), across(p, h.strand, y, True)))) for x, y in clear]
            for s, e in less([(c, d)], taken + worse + less([(c, d)], clear)):
                if e - s < BIN: continue
                runs = []
                for k in range(s // BIN, (e - 1) // BIN + 1):
                    x, y = max(s, k * BIN), min(e, (k + 1) * BIN); sure = 'several' if k in alike or across(p, h.strand, (x + y) // 2) // BIN in alike_up else 'one'
                    if runs and runs[-1][2] == sure: runs[-1][1] = y
                    else: runs.append([x, y, sure])
                for x, y, sure in smooth(runs): mine.append((*sorted((across(p, h.strand, x), across(p, h.strand, y))), x, y, round(m * (y - x) / (d - c)), h.strand, sure))
        if sum(r[3] - r[2] for r in mine) < MIN_BP: continue   # what better matches leave of this one is a scrap
        drawn += mine; taken += [r[2:4] for r in mine]; held += [r[:2] for r in mine]
    return drawn

def smooth(runs):
    """Runs a reader can see: a sure one short of SURE_BP between two unsure ones, or under two bins beside one, is unsure too"""
    held = []
    for i, (s, e, sure) in enumerate(runs):
        by = [r[2] for r in runs[max(0, i - 1):i] + runs[i + 1:i + 2]]
        if sure == 'one' and 'several' in by and (e - s < 2 * BIN or len(by) == 2 and by[0] == by[1] and e - s < SURE_BP): sure = 'several'
        if held and held[-1][2] == sure: held[-1][1] = e
        else: held.append([s, e, sure])
    return held


# ---- tandem arrays

def array(seq):
    """The row's longest tandem array: (start, period, copies), by the distance from each K-mer to its next occurrence"""
    last, gaps, at = {}, collections.Counter(), []
    for i in range(len(seq) - K + 1):
        k = seq[i:i + K]
        if k in last: gaps[(i - last[k]) // 50] += 1; at.append((last[k], i - last[k]))
        last[k] = i
    near = {b: sum(gaps[b + j] for j in (-1, 0, 1)) for b in gaps if b * 50 >= MIN_PERIOD}
    best = None
    for b in sorted(near, key=lambda b: -near[b])[:3]:
        period = sorted(g for _, g in at if abs(g // 50 - b) <= 1); period = period[len(period) // 2]
        starts = sorted(x for x, g in at if abs(g - period) <= 0.03 * period); a = p = starts[0]; run = (0, a, a)
        for x in starts[1:] + [10 ** 12]:
            if x - p > period: run = max(run, (p - a, a, p)); a = x
            p = x
        copies = round((run[2] + K - run[1]) / period) + 1   # the last repeat has none after it; `alike` drops one that is not whole
        if copies >= MIN_COPIES and (best is None or copies * period > best[1] * best[2] * 1.2): best = (run[1], period, copies)
    return best

def alike(row, found, tmp):
    """The longest run of an array's repeats that match a typical one of them, since sequence can also recur at a distance by chance"""
    if not found: return None
    start, period, copies = found; units = [row.bases[start + j * period:start + (j + 1) * period] for j in range(copies)]
    every, best = records(tmp, f'{row.hap}.units', enumerate(units)), set()
    for typical in {copies // 4, copies // 2, 3 * copies // 4}:   # any one can be the odd one
        same = collections.Counter()
        for f, _, cigar in minimap(fasta(tmp, f'{row.hap}.unit', units[typical]), every):
            if f[4] == '+' and alikeness(cigar) >= MIN_ID: same[int(f[0])] = max(same[int(f[0])], sum(n for n, o in cigar if o == '='))
        best = max(best, {j for j, n in same.items() if n >= UNIT_COVER * period}, key=len)
    runs = [[0, 0]]
    for j in range(copies):
        if j in best: runs[-1][1] += 1
        else: runs.append([j + 1, 0])
    first, copies = max(runs, key=lambda r: r[1])
    return (start + first * period, period, copies) if copies >= MIN_COPIES else None

def kinds(rows, arrays, tmp):
    """The repeats of every row's array sorted into kinds, most common first: each is of the first kind whose example it matches"""
    units = {(i, j): r.bases[a[0] + j * a[1]:a[0] + (j + 1) * a[1]] for i, (r, a) in enumerate(zip(rows, arrays)) if a for j in range(a[2])}
    left, kind = list(units), {}
    while left:
        first = left[0]; example = fasta(tmp, 'example', units[first]); fa = records(tmp, 'units', [(n, units[u]) for n, u in enumerate(left)])
        same = {first} | {left[int(f[0])] for f, _, _ in minimap(example, fa) if f[4] == '+' and int(f[10]) >= 0.8 * len(units[first]) and int(f[9]) / int(f[10]) >= KIND}
        for u in same: kind[u] = first
        left = [u for u in left if u not in same]
    order = [k for k, _ in collections.Counter(kind.values()).most_common()]
    return {u: order.index(k) for u, k in kind.items()}

def same_repeat(upper, lower, ua, la, tmp):
    """Whether two rows' arrays are of one repeat, read the same way. A repeat of one is set against two of the other, as they can start apart"""
    repeats = lambda row, a, n: row.bases[a[0] + a[2] // 2 * a[1]:][:n * a[1]]   # from the middle, as those at an end can be odd
    unit, two, same = repeats(lower, la, 1), repeats(upper, ua, 2), 0
    for f, _, cigar in minimap(fasta(tmp, f'{upper.hap}.unit', two), fasta(tmp, f'{lower.hap}.next', unit), '--secondary=no'):
        if f[4] == '+' and alikeness(cigar) >= MIN_ID: same += sum(n for n, o in cigar if o == '=')
    return same >= UNIT_COVER * la[1]

def joins(upper, lower, ua, la, ukinds, lkinds, tmp):
    """The lower row's stretches joined to the upper's. Two rows with one array join its repeats as a whole, but for those at
    its ends whose kind each row has once, which have one partner; the rest of both rows aligns either side of it"""
    if not ua or not la or abs(ua[1] - la[1]) > 0.03 * ua[1] or not same_repeat(upper, lower, ua, la, tmp): return tiles(upper, lower, tmp)
    once = lambda k: ukinds.count(k) == 1 == lkinds.count(k); most = min(len(ukinds), len(lkinds)) - 1; left = right = 0
    while left < most and ukinds[left] == lkinds[left] and once(ukinds[left]): left += 1
    while left + right < most and ukinds[-1 - right] == lkinds[-1 - right] and once(ukinds[-1 - right]): right += 1
    (a, b), (c, d) = ((x[0] + left * x[1], x[0] + (x[2] - right) * x[1]) for x in (ua, la))
    b, d = min(b, len(upper.bases)), min(d, len(lower.bases))
    return [(a, b, c, d, 1, '+', 'array')] + tiles(upper, lower, tmp, [(a, b)], [(c, d)])


# ---- genes

Gene = collections.namedtuple('Gene', 'name strand exons span inside')   # inside: the share of its transcript in the region
Copy = collections.namedtuple('Copy', 'start end strand gene wrong exons share like fit off')   # fit: its matching bases, less WRONG for each that differs. off: where on the row those are

def transcripts(gff, row):
    """Each named gene's exons on the reference row, by its transcript with the most coding sequence, the shortest of those"""
    fields = lambda a: dict(x.split('=', 1) for x in a.split(';') if '=' in x)
    names, found = {}, collections.defaultdict(lambda: [[], 0, '+'])
    for l in gff.splitlines():
        f = l.split('\t')
        if len(f) < 9 or l[0] == '#': continue
        a = fields(f[8]); s, e = int(f[3]) - 1, int(f[4])
        if f[2] in ('exon', 'CDS'):
            for parent in a.get('Parent', '').split(','):
                t = found[parent]; t[2] = f[6]
                if f[2] == 'exon': t[0].append((s, e))
                else: t[1] += e - s
        elif a.get('ID'): names[a['ID']] = a.get('gene_name') or a.get('gene') or a.get('Name')
    best = {}
    for t, (exons, coding, strand) in found.items():
        name = names.get(t)
        if not name or not exons or re.match(r'(LOC|LINC)\d', name): continue
        exons = sorted(set(exons)); span = exons[-1][1] - exons[0][0]; rank = (coding, -span)
        if name in best and rank <= best[name][0]: continue
        kept = [(max(s, row.start), min(e, row.end)) for s, e in exons if s < row.end and e > row.start]
        best[name] = (rank, Gene(name, strand, kept, span, sum(e - s for s, e in kept) / sum(e - s for s, e in exons)))
    short = sorted(n for n, (_, g) in best.items() if 0 < sum(e - s for s, e in g.exons) < PART_BP)
    genes = [g for n, (_, g) in best.items() if g.exons and n not in short]
    past = sorted(g.name for g in genes if g.inside < 1)
    if past: print(f"genes that run past the region, drawn as the part inside: {', '.join(past)}")
    if short: print(f"genes with under {PART_BP} bp of transcript here, not looked for: {', '.join(short)}")
    return genes

def copy_of(g, strand, at, ops, length):
    """What a stretch of a transcript's alignment is a copy of, if of enough"""
    same = sum(n for n, o in ops if o == '='); share = same / length
    # bases the copy lacks or adds in one stretch, as an exon, count against its share and not against its likeness
    off = sum(n for n, o in ops if o == 'X' or o in 'ID' and n < EXON_BP)
    if share < PART_COVER or same < PART_BP or same / (same + off) < LIKE_ID: return None
    start, exons, where = at, [[at, at]], []
    for n, o in ops:
        if o == 'X' or o in 'ID' and n < EXON_BP: where += [at] * n
        if o == 'N': at += n; exons.append([at, at])
        elif o != 'I': at += n; exons[-1][1] = at
    # one exon alone, as an untranslated end, is no copy of a gene of several, and nor is its transcript with no introns
    if len(exons) == 1 < len(g.exons) and (share < GENE_COVER or same > max(e - s for s, e in g.exons) + EXON_BP): return None
    return Copy(start, at, strand, g.name, length - same + sum(n for n, o in ops if o == 'D'), exons, share, same / (same + off) < GENE_ID, same - WRONG * off, where)

def placed(g, transcript, target):
    """Where a gene's transcript aligns to a sequence: for each alignment, the copy it is as a whole, and those it is of if cut at
    each intron far longer than any of the gene's, past which the exons can be of the next copy"""
    paf = subprocess.run(['minimap2', '-t', '2', '-c', '--eqx', '-x', 'splice:hq', '-uf', '-G', '100k', '-N', '500', '-p', '0.3', target, transcript], capture_output=True, text=True, check=True).stdout
    longest = max([b[0] - a[1] for a, b in zip(g.exons, g.exons[1:])], default=0) * 1.5 + INTRON; out = []
    for l in paf.splitlines():
        f = l.split('\t'); length = int(f[1]); at = int(f[7]); pieces = [[at, []]]
        cigar = [(int(n), o) for n, o in re.findall(r'(\d+)([=XIDN])', re.search(r'cg:Z:(\S+)', l).group(1))]
        total = sum(n for n, o in cigar if o in '=X'); past = 0
        for n, o in cigar:
            past += n * (o in '=X')
            # and at a shorter one with a scrap past it, which aligns wherever a few bases match
            if o == 'N' and (n > longest or n > longest - INTRON + BIN and min(past, total - past) < PART_BP): pieces.append([at + n, []])
            else: pieces[-1][1].append((n, o))
            at += n * (o != 'I')
        whole = copy_of(g, f[4], int(f[7]), cigar, length) if all(sum(n for n, o in ops if o in '=X') >= PART_BP for _, ops in pieces) else None; cut = [c for at, ops in pieces if (c := copy_of(g, f[4], at, ops, length))]
        if whole or cut: out.append((whole, cut))
    return out

def copies(genes, row, tmp, reference):
    bp = lambda c: sum(e - s for s, e in c.exons)
    shared = lambda a, b: sum(max(0, min(e, f) - max(s, t)) for s, e in a.exons for t, f in b.exons) if a.strand == b.strand and a.start < b.end and b.start < a.end else 0
    spliced = lambda g: ''.join(reference.bases[s - reference.start:e - reference.start] for s, e in g.exons)
    # minimap2 leaves out a copy where a row has others that match better: hide those found and look again, until there are no more.
    # Each gene is looked for by itself, so that all that fit a copy are compared for its name
    found = []
    for g in genes:
        transcript, left = fasta(tmp, 'transcript', spliced(g) if g.strand == '+' else flip(spliced(g))), bytearray(row.bases, 'ascii')
        mine = []
        while more := placed(g, transcript, fasta(tmp, f'{row.hap}.left', left.decode())):
            mine += more
            for whole, cut in more:
                for c in cut or [whole]:
                    for s, e in c.exons: left[s:e] = b'N' * (e - s)
        # an intron can hold an insertion: with no other copy for its exons to be of, the gene is one
        mine = [mine[0][0]] if len(mine) == 1 and mine[0][0] else [c for whole, cut in mine for c in cut or [whole]]
        # of alignments over each other, the one with most of the gene
        kept = []
        for c in sorted(mine, key=lambda c: -c.share):
            if all(shared(c, k) <= 0.5 * min(bp(c), bp(k)) for k in kept): kept.append(c)
        found += kept
    if row is reference:   # its own genes are where the annotation has them, however well they align
        found += [Copy(g.exons[0][0] - row.start, g.exons[-1][1] - row.start, g.strand, g.name, 0, [[s - row.start, e - row.start] for s, e in g.exons], 1, False, sum(e - s for s, e in g.exons), []) for g in genes]
    on_both = lambda a, b: sum(any(s <= x < e for s, e in b.exons) for x in a.off)
    worse = lambda a, b: on_both(a, b) - on_both(b, a)   # by how many bases, where both align
    # the copies that fit best take their places first, each where none lies
    places = []
    for c in sorted(found, key=lambda c: (-c.fit, c.wrong)):
        on = [p for p in places if shared(c, p[0]) > 0.5 * min(bp(c), bp(p[0]))]
        inside = any(c.gene in {o.gene for o in p} and c.strand == p[0].strand and c.start < p[0].end and p[0].start < c.end for p in places)
        if not on and not inside: places.append([c])
        elif on: on[0].append(c)
    names, inside, named = {g.name for g in genes}, {g.name: g.inside for g in genes}, []
    for p in sorted(places, key=lambda p: p[0].start):
        # genes are compared where both align, as a longer transcript has more to match, and those alike there by what they miss
        rival = sorted((c for c in p if c.share >= GENE_COVER or shared(c, p[0]) >= 0.5 * max(bp(c), bp(p[0]))), key=lambda c: c.wrong); best = rival[0]
        for c in rival[1:]:
            if worse(best, c) >= NAMED_BY: best = c
        alike = [c for c in rival if worse(c, best) < NAMED_BY and c.wrong < best.wrong + NAMED_BY]
        best = max(alike, key=bp); near = sorted({c.gene for c in alike if bp(c) > 0.9 * bp(best)})   # a longer one that is all here is no chance
        # which gene one only like a gene is nearest says little: neighbouring rows' copies of one allele can differ in it
        if best.like: near = sorted({c.gene for c in found if shared(c, best) > 0.5 * min(bp(c), bp(best))})
        start = os.path.commonprefix(near)
        if any(n[len(start):len(start) + 1].isdigit() for n in near): start = start.rstrip('0123456789')   # KRT16 and KRT17 share KRT, not KRT1
        name = near[0] if len(near) == 1 else start if len(start) > 1 and start not in names else '/'.join(near)
        what = ' part' if best.share < HALF else '-like' if best.like else ' differs' if best.share < GENE_COVER else ''
        named.append(best._replace(gene=name + ('-like' if best.like and what == ' part' else '') + what, share=best.share * inside[best.gene]))
    return named

def write_genes(rows, prefix, tmp, gff):
    genes = transcripts(gff, rows[0])
    for r in rows:
        found = copies(genes, r, tmp, rows[0]) if genes else []
        with open(f"{prefix}/{r.hap.replace('#', '.')}.genes.bed", 'w') as bed:
            for c in found:
                a, b = r.start + c.start, r.start + c.end
                bed.write('\t'.join(map(str, [r.contig, a, b, c.gene, int(1000 * c.share), c.strand, a, b, 0, len(c.exons), ','.join(str(e - s) for s, e in c.exons), ','.join(str(s - c.start) for s, _ in c.exons)])) + '\n')
        print(f"{r.hap}: {', '.join(c.gene + (f' {100 * c.share:.0f}%' if c.share < GENE_COVER else '') + ('' if c.strand == '+' else ' -') for c in found) or 'no gene of those'}")

def annotation(region, tmp):
    """The genes over the region, each read whole: one that runs past it cannot be told by what lies inside"""
    file = os.environ.get('GENES', GENES); file = os.path.abspath(file) if os.path.exists(file) else file
    def read(a, b):
        run = subprocess.run(['tabix', file, f'{contig}:{a}-{b}'], cwd=tmp, capture_output=True, text=True)
        if run.returncode: sys.exit(run.stderr)
        return run.stdout
    contig, a, b = re.fullmatch(r'(.+):([\d,]+)-([\d,]+)', region).groups(); a, b = (int(x.replace(',', '')) for x in (a, b))
    ends = [(int(f[3]), int(f[4])) for f in (l.split('\t') for l in read(a, b).splitlines()) if len(f) > 8]
    return read(min([a] + [s for s, _ in ends]), max([b] + [e for _, e in ends]))


def main():
    region, prefix, haps = sys.argv[1], sys.argv[2], sys.argv[3].split(',')
    tmp = f'{prefix}/tmp'; os.makedirs(tmp, exist_ok=True)
    given = os.environ.get('INDEX_CSV'); text = open(given).read() if given else urllib.request.urlopen(INDEX, timeout=60).read().decode()
    index = {f"{r['sample_id']}#{r['haplotype']}": r['assembly'] for r in csv.DictReader(io.StringIO(text))}
    unknown = [h for h in haps if h not in index]
    if unknown: sys.exit(f"no HPRC release 2 assembly for {', '.join(unknown)}")
    with ThreadPoolExecutor(4) as pool: rows = list(pool.map(lambda r: bases(r, index, tmp), spans(region, haps)))
    ref = rows[0]; whole = fasta(tmp, 'GRCh38.wide', ref.before + ref.bases + ref.after)
    with ThreadPoolExecutor(4) as pool: short = [(r.hap, why) for r, why in zip(rows[1:], pool.map(lambda r: cut_short(ref, whole, r, tmp), rows[1:])) if why]
    if short: sys.exit('\n'.join(f"{hap} {', and '.join(why)}" for hap, why in short) + f'\nA wider region than {region} may have these rows whole')
    for r in rows: fasta(tmp, f'{r.hap}.row', r.bases)   # kept, to check a figure against
    draw(rows, prefix, tmp)
    write_genes(rows, prefix, tmp, annotation(region, tmp))

def draw(rows, prefix, tmp):
    arrays = [alike(r, array(r.bases), tmp) for r in rows]; kind = kinds(rows, arrays, tmp) if any(arrays) else {}
    with open(f'{prefix}/ribbons.paf', 'w') as paf:
        for i, (u, l) in enumerate(zip(rows, rows[1:])):
            of = lambda i: [kind[i, j] for j in range(arrays[i][2])] if arrays[i] else []
            bp = collections.Counter()
            for a, b, c, d, m, strand, sure in joins(u, l, arrays[i], arrays[i + 1], of(i), of(i + 1), tmp):
                bp[sure] += d - c
                paf.write('\t'.join(map(str, [f'{u.hap}#{u.contig}', u.end, u.start + a, u.start + b, strand, f'{l.hap}#{l.contig}', l.end, l.start + c, l.start + d, m, max(b - a, d - c), 60, f'rp:Z:{sure}'])) + '\n')
            n = len(l.bases); print(f'{l.hap} on {u.hap}: ' + ', '.join(f'{k} {100 * v / n:.0f}%' for k, v in bp.most_common()) + f', nothing {100 * (n - sum(bp.values())) / n:.0f}%')
    with open(f'{prefix}/rows.tsv', 'w') as out:
        out.write('hap\tcontig\tstart\tend\tperiod\trepeats\n')
        for i, (r, a) in enumerate(zip(rows, arrays)):
            out.write('\t'.join(map(str, [r.hap, r.contig, r.start, r.end, a[1] if a else 0, a[2] if a else 0])) + '\n')
            with open(f"{prefix}/{r.hap.replace('#', '.')}.repeats.bed", 'w') as bed:
                for j in range(a[2] if a else 0): bed.write(f'{r.contig}\t{r.start + a[0] + j * a[1]}\t{r.start + a[0] + (j + 1) * a[1]}\tkind {kind[i, j] + 1}\t0\t+\n')
            if a: print(f"{r.hap}: {a[2]} repeats of {a[1]} bp, kinds {''.join(str(kind[i, j] + 1) for j in range(a[2]))}")

if __name__ == '__main__': main()
