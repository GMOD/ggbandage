#!/usr/bin/env python3
"""Alignments and repeats for a figure of haplotype rows, from a region of the HPRC walk file:

  build-synteny-rows.py chr6:160,600,001-160,665,000 kiv2 HG00097#1,HG00133#2

Rows stack in the order given, GRCh38 first. Writes into the directory <prefix>:
  rows.tsv      each row's contig, stretch, and its tandem repeat, where it has one
  ribbons.paf   each row joined to the row above, for ggjbrowse's jbrowse_multiway(). Tag rp says how sure a join is:
                  one      the row above matches this stretch best in one place
                  several  another place matches it as well, within CLOSE; the best-scoring one is drawn
                  array    the repeats of a tandem array, whose copies cannot be told apart, joined as a whole
  <row>.genes.bed     each copy of a GRCh38 gene on the row, with its exons, found by aligning the gene's transcript to the
                  row's own sequence. It takes a gene's name where that gene fits it best by NAMED_BY bases or more, and
                  else the start the names of those that fit alike share: AMY1 for AMY1A, AMY1B and AMY1C
  <row>.repeats.bed   each repeat of the array, named for its kind: those KIND or more identical to one example

A stretch is joined once, to its best match of MIN_BP or more at MIN_ID or more. One with none, or a scrap under BIN that
other joins leave over, is joined to nothing.
Genes come from RefSeq, or the bgzipped GFF3 that GENES names; those with no name but a LOC or LINC number are left out.
Needs Rscript with ggbandage, samtools, tabix, minimap2.
"""
import bisect, collections, csv, io, json, os, re, subprocess, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor

WALKS = 'https://jbrowse.org/demos/hprc/hprc-v2.1-mc-grch38-f8.GRCh38.walks.gz'
INDEX = 'https://raw.githubusercontent.com/human-pangenomics/hprc_intermediate_assembly/main/data_tables/assemblies_release2_v1.0.index.csv'
GENES = 'https://jbrowse.org/ucsc/hg38/ncbiRefSeq.gff.gz'
MIN_BP, MIN_ID = 2000, 0.95   # an alignment drawn
SPLIT = 100                   # an indel this long cuts a ribbon, so none covers sequence the other row lacks
BIN = 1000                    # the stretch a rival match is looked for in
CLOSE = 0.002                 # identity within this of the best is as good a match
SURE_BP = 5000                # how far a match has to be the best alone, amid others as good, to be called so
KIND = 0.98                   # identity to a kind's example that makes a repeat one of it
GENE_COVER, GENE_ID = 0.95, 0.95   # of a transcript's bases, what makes a copy of its gene
NAMED_BY = 5                       # bases a gene fits a copy better by than any other, to name it
MIN_PERIOD, MIN_COPIES, K = 500, 3, 31
flip = lambda s: s[::-1].translate(str.maketrans('ACGTN', 'TGCAN'))

Row = collections.namedtuple('Row', 'hap contig start end bases')
Hit = collections.namedtuple('Hit', 'score strand pieces bins')   # pieces: (upper from, to, lower from, to, matches)


# ---- rows

def spans(region, haps):
    """Each haplotype's stretch over the region, by its walk. One in pieces is refused: what lies between is unknown"""
    r = 'a <- commandArgs(TRUE); cat(ggbandage::bandage_gfa(a[1], a[2], haplotypes = strsplit(a[3], ",")[[1]], unabridged = "none", context = 0))'
    gfa = subprocess.run(['Rscript', '-e', os.environ.get('GGBANDAGE_LOAD', '') + r, WALKS, region, ','.join(haps)], capture_output=True, text=True)
    if gfa.returncode: sys.exit(gfa.stderr)
    found = collections.defaultdict(list)
    for l in gfa.stdout.split('\n'):
        if l.startswith('W\t'):
            f = l.split('\t'); found[f'{f[1]}#{f[2]}'].append((f[3], int(f[4]), int(f[5]), f[6].count('<') > f[6].count('>')))
    out = []
    for hap in ['GRCh38#0'] + haps:
        if len(found[hap]) != 1: sys.exit(f'{hap}: {len(found[hap])} pieces over {region}, where a row is one stretch of one contig')
        out.append((hap, *found[hap][0]))
    return out

def bases(row, index, tmp):
    hap, contig, start, end, reverse = row
    if hap.startswith('GRCh38'):
        url = f'https://api.genome.ucsc.edu/getData/sequence?genome=hg38;chrom={contig};start={start};end={end}'
        seq = json.load(urllib.request.urlopen(url, timeout=60))['dna']
    else:
        fa = index[hap].replace('s3://human-pangenomics/', 'https://s3-us-west-2.amazonaws.com/human-pangenomics/')
        cwd = f'{tmp}/{hap}'; os.makedirs(cwd, exist_ok=True)   # samtools leaves the index it fetched where it runs
        run = subprocess.run(['samtools', 'faidx', fa, f'{hap}#{contig}:{start + 1}-{end}'], cwd=cwd, capture_output=True, text=True)
        seq = ''.join(run.stdout.split('\n')[1:])
    seq = seq.upper()
    if len(seq) != end - start: sys.exit(f'{hap}: read {len(seq)} of {end - start} bases')
    if 'N' * 10 in seq: sys.exit(f'{hap}: a gap in the assembly here can hide sequence')
    if reverse: sys.exit(f'{hap}: its contig runs against GRCh38 here, which this script does not draw yet')
    return Row(hap, contig, start, end, seq)


# ---- alignments of a lower row to the upper

def minimap(target, query, *extra):
    out = subprocess.run(['minimap2', '-t', '2', '-c', '--eqx', '-x', 'asm20', *extra, target, query], capture_output=True, text=True, check=True).stdout
    for l in out.splitlines():
        f = l.split('\t'); tags = dict((t[:2], t[5:]) for t in f[12:])
        yield f, int(tags['AS']), [(int(n), o) for n, o in re.findall(r'(\d+)([=XID])', tags['cg'])]

def hits(target, query, offset=0):
    for f, score, cigar in minimap(target, query, '-P'):
        same = sum(n for n, o in cigar if o == '='); diff = sum(n for n, o in cigar if o == 'X' or n < SPLIT and o in 'ID')
        if same + diff < MIN_BP or same / (same + diff) < MIN_ID: continue
        up, back = int(f[7]), f[4] == '-'; lo = offset + int(f[3] if back else f[2]); way = -1 if back else 1
        pieces, bins, at, match = [], collections.defaultdict(lambda: [0, 0]), (up, lo), 0
        def close():
            if up - at[0] >= SPLIT: pieces.append((at[0], up, min(at[1], lo), max(at[1], lo), match))
        for n, o in cigar:
            if o in '=X':
                a, b = sorted((lo, lo + way * n))
                while a < b:
                    e = min(b, (a // BIN + 1) * BIN); bins[a // BIN][o == 'X'] += e - a; a = e
                up += n; lo += way * n; match += n * (o == '=')
            else:
                if n >= SPLIT: close()
                else: bins[lo // BIN][1] += n
                if o == 'D': up += n
                else: lo += way * n
                if n >= SPLIT: at, match = (up, lo), 0
        close(); yield Hit(score, f[4], pieces, {b: (s, d) for b, (s, d) in bins.items()})

def tiles(upper, lower, tmp):
    """The lower row cut into stretches, each with its best match above, and whether another place matches it as well"""
    write = lambda name, seq: (open(f'{tmp}/{name}.fa', 'w').write(f'>{name}\n{seq}\n'), f'{tmp}/{name}.fa')[1]
    tag = f'{upper.hap}.{lower.hap}'; target = write(f'{tag}.upper', upper.bases)
    found = list(hits(target, write(f'{tag}.lower', lower.bases)))
    for again in range(2):
        found.sort(key=lambda h: -h.score); owned = bytearray(len(lower.bases)); out = []
        for n, h in enumerate(found):
            for a, b, c, d, m in h.pieces:
                for g in re.finditer(rb'\x00+', bytes(owned[c:d])):
                    s, e = c + g.start(), c + g.end(); f = lambda y: a + round((y - c) / (d - c) * (b - a)) if h.strand == '+' else b - round((y - c) / (d - c) * (b - a))
                    if e - s >= BIN: out.append((*sorted((f(s), f(e))), s, e, round(m * (e - s) / (d - c)), h.strand, n))
            for *_, c, d, m in h.pieces: owned[c:d] = b'\x01' * (d - c)
        # minimap2 can chain across a stretch and leave it out, though it matches: align what is left by itself
        left = [] if again else [g.span() for g in re.finditer(rb'\x00{%d,}' % MIN_BP, bytes(owned))]
        more = [h for s, e in left for h in hits(target, write(f'{tag}.left', lower.bases[s:e]), s)]
        if not more: break
        found += more
    identity = lambda h, b: h.bins[b][0] / sum(h.bins[b]) if b in h.bins and sum(h.bins[b]) >= BIN / 2 else None
    centre = lambda h, x: next((a + (x - c) * (b - a) // (d - c) if h.strand == '+' else b - (x - c) * (b - a) // (d - c) for a, b, c, d, _ in h.pieces if c <= x < d), None)
    drawn = []
    for a, b, c, d, m, strand, n in out:
        runs = []
        for k in range(c // BIN, (d - 1) // BIN + 1):
            s, e = max(c, k * BIN), min(d, (k + 1) * BIN); mine = identity(found[n], k); x = (s + e) // 2; here = centre(found[n], x)
            rivals = [h for i, h in enumerate(found) if i != n and mine is not None and (r := identity(h, k)) is not None and r >= mine - CLOSE and (o := centre(h, x)) is not None and here is not None and abs(o - here) > BIN]
            sure = 'several' if rivals else 'one'
            if runs and runs[-1][2] == sure: runs[-1][1] = e
            else: runs.append([s, e, sure])
        runs = smooth(runs)
        for s, e, sure in runs:
            f = lambda y: a + round((y - c) / (d - c) * (b - a)) if strand == '+' else b - round((y - c) / (d - c) * (b - a))
            drawn.append((*sorted((f(s), f(e))), s, e, round(m * (e - s) / (d - c)), strand, sure))
    return drawn

def smooth(runs):
    """Runs a reader can see: one short of SURE_BP between two unsure ones is unsure too, and one under two bins joins its neighbour"""
    held = [[s, e, 'several' if 0 < i < len(runs) - 1 and e - s < SURE_BP and runs[i - 1][2] == runs[i + 1][2] == 'several' else sure] for i, (s, e, sure) in enumerate(runs)]
    out = [held[0]]
    for s, e, sure in held[1:]:
        if sure == out[-1][2] or e - s < 2 * BIN: out[-1][1] = e
        else: out.append([s, e, sure])
    if len(out) > 1 and out[0][1] - out[0][0] < 2 * BIN: out[1][0] = out[0][0]; out = out[1:]
    return out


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
        copies = int((run[2] - run[1]) / period) + 1
        if copies >= MIN_COPIES and (best is None or copies * period > best[1] * best[2] * 1.2): best = (run[1], period, copies)
    return best

def kinds(rows, arrays, tmp):
    """The repeats of every row's array sorted into kinds, most common first: each is of the first kind whose example it matches"""
    units = {(i, j): r.bases[a[0] + j * a[1]:a[0] + (j + 1) * a[1]] for i, (r, a) in enumerate(zip(rows, arrays)) if a for j in range(a[2])}
    left, kind, example = list(units), {}, f'{tmp}/example.fa'
    while left:
        first = left[0]; open(example, 'w').write(f'>x\n{units[first]}\n'); fa = f'{tmp}/units.fa'
        open(fa, 'w').write(''.join(f'>{n}\n{units[u]}\n' for n, u in enumerate(left)))
        alike = {first} | {left[int(f[0])] for f, _, _ in minimap(example, fa) if f[4] == '+' and int(f[10]) >= 0.8 * len(units[first]) and int(f[9]) / int(f[10]) >= KIND}
        for u in alike: kind[u] = first
        left = [u for u in left if u not in alike]
    order = [k for k, _ in collections.Counter(kind.values()).most_common()]
    return {u: order.index(k) for u, k in kind.items()}

def joins(upper, lower, ua, la, ukinds, lkinds, tmp):
    """The lower row's stretches joined to the upper's. Two rows with one array join its repeats as a whole, but for those at
    its ends whose kind each row has once, which have one partner; the rest of both rows aligns either side of it"""
    if not ua or not la or abs(ua[1] - la[1]) > 0.03 * ua[1]: return tiles(upper, lower, tmp)
    once = lambda k: ukinds.count(k) == 1 == lkinds.count(k); most = min(len(ukinds), len(lkinds)) - 1; left = right = 0
    while left < most and ukinds[left] == lkinds[left] and once(ukinds[left]): left += 1
    while left + right < most and ukinds[-1 - right] == lkinds[-1 - right] and once(ukinds[-1 - right]): right += 1
    (a, b), (c, d) = ((x[0] + left * x[1], x[0] + (x[2] - right) * x[1]) for x in (ua, la))
    out = [(a, b, c, d, 1, '+', 'array')]
    for x, y, u, l in ((0, 0, upper.bases[:a], lower.bases[:c]), (b, d, upper.bases[b:], lower.bases[d:])):
        for f, t, g, h, *rest in tiles(upper._replace(bases=u), lower._replace(bases=l), tmp): out.append((f + x, t + x, g + y, h + y, *rest))
    return out


# ---- genes

Gene = collections.namedtuple('Gene', 'name strand exons span')
Copy = collections.namedtuple('Copy', 'start end strand gene wrong exons')

def transcripts(gff, row):
    """Each named gene wholly inside the reference row, by its transcript with the most coding sequence, the shortest of those"""
    fields = lambda a: dict(x.split('=', 1) for x in a.split(';') if '=' in x)
    names, found, cut = {}, collections.defaultdict(lambda: [[], 0, '+']), set()
    for l in gff.splitlines():
        f = l.split('\t')
        if len(f) < 9 or l[0] == '#': continue
        a = fields(f[8]); s, e = int(f[3]) - 1, int(f[4])
        if f[2] in ('exon', 'CDS'):
            for parent in a.get('Parent', '').split(','):
                t = found[parent]; t[2] = f[6]
                if f[2] == 'exon': t[0].append((s, e))
                else: t[1] += e - s
        elif a.get('ID'): names[a['ID']] = a.get('gene_name') or a.get('gene') or a.get('Name'); cut |= {a['ID']} if s < row.start or e > row.end else set()
    best, missed = {}, set()
    for t, (exons, coding, strand) in found.items():
        name = names.get(t)
        if not name or not exons or re.match(r'(LOC|LINC)\d', name): continue
        exons = sorted(set(exons)); span = exons[-1][1] - exons[0][0]
        if t in cut: missed.add(name); continue
        if name not in best or (coding, -span) > best[name][0]: best[name] = ((coding, -span), Gene(name, strand, exons, span))
    missed -= set(best)
    if missed: print(f"genes that run past the region, not drawn: {', '.join(sorted(missed))}")
    return [g for _, g in best.values()]

def copies(genes, row, tmp, reference):
    fa, target = f'{tmp}/transcripts.fa', f'{tmp}/{row.hap}.row.fa'
    spliced = lambda g: ''.join(reference.bases[s - reference.start:e - reference.start] for s, e in g.exons)
    open(fa, 'w').write(''.join(f">{i}\n{spliced(g) if g.strand == '+' else flip(spliced(g))}\n" for i, g in enumerate(genes)))
    open(target, 'w').write(f'>row\n{row.bases}\n')
    out = subprocess.run(['minimap2', '-t', '2', '-c', '--eqx', '-x', 'splice:hq', '-uf', '-G', '100k', '-N', '500', '-p', '0.3', target, fa], capture_output=True, text=True, check=True).stdout
    found = []
    for l in out.splitlines():
        f = l.split('\t'); g = genes[int(f[0])]; length = int(f[1]); start, end = int(f[7]), int(f[8])
        cigar = [(int(n), o) for n, o in re.findall(r'(\d+)([=XIDN])', re.search(r'cg:Z:(\S+)', l).group(1))]
        same = sum(n for n, o in cigar if o == '='); wrong = length - same + sum(n for n, o in cigar if o == 'D')
        # a chain that takes some exons from one copy and the rest from the next spans far more than the gene
        if same < GENE_COVER * length or wrong > (1 - GENE_ID) * length or end - start > 1.5 * g.span + 10000: continue
        exons, at = [[start, start]], start
        for n, o in cigar:
            if o == 'N': at += n; exons.append([at, at])
            elif o != 'I': at += n; exons[-1][1] = at
        found.append(Copy(start, end, f[4], g.name, wrong, exons))
    out = []
    for c in sorted(found, key=lambda c: c.start):              # those on one place, whichever gene they are of
        alike = lambda o: o.strand == c.strand and min(o.end, c.end) - max(o.start, c.start) > 0.5 * min(o.end - o.start, c.end - c.start)
        here = next((g for g in out if any(alike(o) for o in g)), None)
        if here: here.append(c)
        else: out.append([c])
    named = []
    for g in out:
        g.sort(key=lambda c: c.wrong / sum(e - s for s, e in c.exons)); best = g[0]
        near = sorted({c.gene for c in g if c.wrong < best.wrong + NAMED_BY})
        shared = os.path.commonprefix(near) if len(near) > 1 else near[0]
        named.append(best._replace(gene=shared if len(shared) > 1 else '/'.join(near)))
    return named

def write_genes(rows, prefix, tmp, gff):
    genes = transcripts(gff, rows[0])
    for r in rows:
        found = copies(genes, r, tmp, rows[0]) if genes else []
        with open(f"{prefix}/{r.hap.replace('#', '.')}.genes.bed", 'w') as bed:
            for c in found:
                a, b = r.start + c.start, r.start + c.end
                bed.write('\t'.join(map(str, [r.contig, a, b, c.gene, 0, c.strand, a, b, 0, len(c.exons), ','.join(str(e - s) for s, e in c.exons), ','.join(str(s - c.start) for s, _ in c.exons)])) + '\n')
        print(f"{r.hap}: {' '.join(c.gene + ('' if c.strand == '+' else '-') for c in found) or 'no gene'}")

def annotation(region, tmp):
    run = subprocess.run(['tabix', os.path.abspath(g) if os.path.exists(g := os.environ.get('GENES', GENES)) else g, region.replace(',', '')], cwd=tmp, capture_output=True, text=True)
    if run.returncode: sys.exit(run.stderr)
    return run.stdout


def main():
    region, prefix, haps = sys.argv[1], sys.argv[2], sys.argv[3].split(',')
    tmp = f'{prefix}/tmp'; os.makedirs(tmp, exist_ok=True)
    given = os.environ.get('INDEX_CSV'); text = open(given).read() if given else urllib.request.urlopen(INDEX, timeout=60).read().decode()
    index = {f"{r['sample_id']}#{r['haplotype']}": r['assembly'] for r in csv.DictReader(io.StringIO(text))}
    unknown = [h for h in haps if h not in index]
    if unknown: sys.exit(f"no HPRC release 2 assembly for {', '.join(unknown)}")
    with ThreadPoolExecutor(4) as pool: rows = list(pool.map(lambda r: bases(r, index, tmp), spans(region, haps)))
    draw(rows, prefix, tmp)
    write_genes(rows, prefix, tmp, annotation(region, tmp))

def draw(rows, prefix, tmp):
    arrays = [array(r.bases) for r in rows]; kind = kinds(rows, arrays, tmp) if any(arrays) else {}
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
