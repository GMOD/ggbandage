#!/usr/bin/env bash
# Builds inst/extdata/yeast-chr1.gfa.gz, the Minigraph-Cactus graph of
# Saccharomyces cerevisiae chromosome I in 15 strains, referenced on CASBIT01
# (https://zenodo.org/records/10932490, pggb_vs_mgc.zip), with each walk
# named by the strain code its BioSample gives, such as AKR, and its contig chrI,
# and the segments CASBIT01 lays out placed on CKB#0#chrI:
#   build-yeast-chr1.sh
# Needs curl, unzip and gzip.
set -euo pipefail
out=${1:-inst/extdata/yeast-chr1.gfa.gz}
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
1' "$tmp/15_yeast_mgc_CASBIT01_chr_1.gfa" | gzip -9 >"$out"
