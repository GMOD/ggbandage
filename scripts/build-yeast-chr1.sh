#!/usr/bin/env bash
# Builds inst/extdata/yeast-chr1-insertions.gfa.gz from the Minigraph-Cactus
# graph of Saccharomyces cerevisiae chromosome I in 15 strains, referenced on
# CASBIT01 (https://zenodo.org/records/10932490, pggb_vs_mgc.zip):
#   build-yeast-chr1.sh
# Each walk is named by the strain code its BioSample gives, such as AKR, on
# contig chrI, and the segments CASBIT01 lays out are placed on CKB#0#chrI.
# The graph keeps CKB and six strains, each with an insertion of 5 to 14 kb,
# each walk cut to its steps between its first and last step on CKB from
# 140,000 to 172,000 bp and starting where those steps start on its contig,
# and the segments and links those steps take.
# Needs curl, unzip, gzip and python3.
set -euo pipefail
out=${1:-inst/extdata/yeast-chr1-insertions.gfa.gz}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

curl -sfL -o "$tmp/graphs.zip" \
  "https://zenodo.org/records/10932490/files/pggb_vs_mgc.zip?download=1"
unzip -q -d "$tmp" "$tmp/graphs.zip" 15_yeast_mgc_CASBIT01_chr_1.gfa

awk -F'\t' -v OFS='\t' '
BEGIN {
  split("CASBIT01 CKB CASBIW01 AKR CASBIZ01 ASN CASBJG01 AIS CASBJH01 CLL " \
        "CASBJI01 ASB CASBJJ01 AEL CASBJL01 AAC CASBJM01 ALI CASBJN01 CNT " \
        "CASBJQ01 AIF CASBJS01 CMF CASBJT01 BFH CASBJU01 BBF CASBJV01 BPK", a, " ")
  for (i = 1; i < 30; i += 2) strain[a[i]] = a[i + 1]
}
$1 == "H" { sub(/RS:Z:CASBIT01/, "RS:Z:CKB") }
$1 == "S" { sub(/SN:Z:CASBIT01#CASBIT01/, "SN:Z:CKB#0#chrI") }
$1 == "W" { $2 = strain[$2]; $4 = "chrI" }
1' "$tmp/15_yeast_mgc_CASBIT01_chr_1.gfa" >"$tmp/named.gfa"

python3 - "$tmp/named.gfa" CKB,ALI,ASB,CNT,CLL,ASN,CMF 140000 172000 <<'EOF' | gzip -9 >"$out"
import re, sys
path, kept_walks, start, end = sys.argv[1], set(sys.argv[2].split(',')), int(sys.argv[3]), int(sys.argv[4])
segments, links, walks, header = {}, [], [], []
for line in open(path):
    f = line.rstrip('\n').split('\t')
    {'S': lambda: segments.__setitem__(f[1], f), 'L': lambda: links.append(f),
     'W': lambda: walks.append(f)}.get(f[0], lambda: header.append(f))()
steps = lambda w: re.findall(r'([<>])([^<>]+)', w[6])
reference = next(w for w in walks if w[1] == 'CKB')
at, bp = {}, int(reference[4])
for _, node in steps(reference):
    at.setdefault(node, bp)
    bp += len(segments[node][2])
used, taken_links, out = set(), set(), []
for w in walks:
    if w[1] in kept_walks:
        taken = steps(w)
        on = [i for i, (_, node) in enumerate(taken) if start <= at.get(node, -1) < end]
        cut = taken[on[0]:on[-1] + 1]
        used.update(node for _, node in cut)
        taken_links.update(((a[1], a[0]), (b[1], b[0])) for a, b in zip(cut, cut[1:]))
        before = int(w[4]) + sum(len(segments[node][2]) for _, node in taken[:on[0]])
        length = sum(len(segments[node][2]) for _, node in cut)
        out.append([w[0], w[1], w[2], w[3], str(before), str(before + length),
                    ''.join(o + n for o, n in cut)])
flip = {'>': '<', '<': '>'}
def walked(l):
    a, b = (l[1], '>' if l[2] == '+' else '<'), (l[3], '>' if l[4] == '+' else '<')
    back = ((b[0], flip[b[1]]), (a[0], flip[a[1]]))
    return (a, b) in taken_links or back in taken_links
lines = header + [segments[n] for n in segments if n in used] + \
    [l for l in links if l[1] in used and l[3] in used and walked(l)] + out
sys.stdout.write(''.join('\t'.join(f) + '\n' for f in lines))
EOF
