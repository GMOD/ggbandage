#!/usr/bin/env python3
"""Tests of build-synteny-rows.py on made-up sequence, where what joins what is known. Needs minimap2:  scripts/test-synteny-rows.py"""
import importlib.util, os, random, sys, tempfile, unittest

sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location('rows', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build-synteny-rows.py'))
t = importlib.util.module_from_spec(spec); spec.loader.exec_module(t)

R = random.Random(1)
dna = lambda n: ''.join(R.choices('ACGT', k=n))
def changed(seq, rate): return ''.join(R.choice('ACGT'.replace(c, '')) if R.random() < rate else c for c in seq)
LEFT, RIGHT, MID, GENE = dna(20000), dna(20000), dna(8000), dna(12000)
LIKE = changed(GENE, 0.03)   # a gene and one like it, as RHD and RHCE


class Case(unittest.TestCase):
    def setUp(self): self.dir = tempfile.TemporaryDirectory(); self.tmp = self.dir.name
    def tearDown(self): self.dir.cleanup()
    def row(self, seq, hap='h', before='', after=''): return t.Row(hap, 'c', 0, len(seq), seq, before, after)
    def tiles(self, upper, lower): return t.tiles(self.row(upper, 'u'), self.row(lower, 'l'), self.tmp)
    def joined(self, drawn, a, b, side=2): return sum(max(0, min(b, r[side + 1]) - max(a, r[side])) for r in drawn)


class Joins(Case):
    both, one = LEFT + GENE + MID + LIKE + RIGHT, LEFT + MID + LIKE + RIGHT

    def test_a_gene_the_row_above_lacks_is_joined_to_nothing(self):
        drawn = self.tiles(self.one, self.both)
        self.assertLess(self.joined(drawn, 20000, 32000), 1000)
        self.assertGreater(self.joined(drawn, 40000, 52000), 11000)

    def test_a_loss_and_a_gain_draw_alike(self):
        loss = sorted((*r[2:4], *r[:2]) for r in self.tiles(self.both, self.one)); gain = sorted(r[:4] for r in self.tiles(self.one, self.both))
        self.assertEqual(len(loss), len(gain))
        for x, y in zip(loss, gain):
            for p, q in zip(x, y): self.assertLessEqual(abs(p - q), t.BIN)

    def test_no_sequence_is_joined_twice(self):
        drawn = self.tiles(LEFT + GENE + RIGHT, LEFT + GENE + GENE + RIGHT)
        for side in (0, 2):
            spans = sorted(r[side:side + 2] for r in drawn)
            for (_, end), (start, _) in zip(spans, spans[1:]): self.assertLessEqual(end, start)

    def test_a_copy_that_could_be_either_of_two_is_said_to_be(self):
        drawn = self.tiles(LEFT + GENE + RIGHT, LEFT + GENE + GENE + RIGHT)
        self.assertGreater(sum(r[3] - r[2] for r in drawn if r[6] == 'several'), 9000)
        self.assertGreater(sum(r[3] - r[2] for r in drawn if r[6] == 'one'), 36000)

    def test_either_row_can_have_the_two(self):
        for pair in ((LEFT + GENE + MID + GENE + RIGHT, LEFT + GENE + MID + RIGHT), (LEFT + GENE + MID + RIGHT, LEFT + GENE + MID + GENE + RIGHT)):
            self.assertGreater(sum(r[3] - r[2] for r in self.tiles(*pair) if r[6] == 'several'), 9000)

    def test_a_small_loss_in_a_gene_does_not_give_its_place_to_one_like_it(self):
        short = GENE[:6500] + GENE[6560:]
        drawn = self.tiles(LEFT + GENE + MID + RIGHT, LEFT + short + MID + LIKE + RIGHT)
        self.assertEqual(self.joined(drawn, 20000 + len(short) + 8000, 20000 + len(short) + 20000) // 1000, 0)
        self.assertGreater(self.joined(drawn, 20000, 20000 + len(short)), len(short) - 200)

    def test_an_unlike_stretch_between_like_ones_is_left_out(self):
        drawn = self.tiles(LEFT + MID + RIGHT, LEFT + changed(MID, 0.13) + RIGHT)
        self.assertLess(self.joined(drawn, 20000, 28000), 2000); self.assertGreater(sum(r[3] - r[2] for r in drawn), 38000)

    def test_an_inversion_is_joined_backwards(self):
        drawn = self.tiles(LEFT + GENE + RIGHT, LEFT + t.flip(GENE) + RIGHT)
        self.assertGreater(sum(r[3] - r[2] for r in drawn if r[5] == '-'), 11000)


class Pieces(unittest.TestCase):
    def test_pieces_in_a_row_on_one_contig_are_one_stretch(self):
        self.assertEqual(t.joined([('c', 9000, 12000, False), ('c', 100, 5000, False)]), [('c', 100, 12000, False)])

    def test_others_are_not(self):
        for other in (('d', 6000, 9000, False), ('c', 6000, 9000, True), ('c', 900000, 903000, False), ('c', 4000, 9000, False)):
            self.assertEqual(len(t.joined([('c', 100, 5000, False), other])), 2)


class WholeRows(Case):
    unit = GENE + MID; before, after = dna(30000), dna(30000)
    ref = LEFT + unit + RIGHT[:3000]

    def why(self, seq, before=None, after=None, common=()):
        ref = self.row(self.ref, 'GRCh38#0', self.before, self.after)._replace(common=common); whole = t.fasta(self.tmp, 'whole', ref.before + ref.bases + ref.after)
        return t.cut_short(ref, whole, self.row(seq, 'h', self.before if before is None else before, self.after if after is None else after), self.tmp)

    def test_a_whole_row_passes(self): self.assertEqual(self.why(changed(self.ref, 0.002)), [])
    def test_so_does_one_with_a_loss_or_a_further_copy(self):
        self.assertEqual(self.why(LEFT + RIGHT[:3000]), [])
        self.assertEqual(self.why(LEFT + self.unit * 2 + RIGHT[:3000]), [])

    def test_a_row_that_stops_partway_is_told(self):   # as haptoglobin's did, where the contig has a further copy
        cut = 26000; why = self.why(self.ref[:cut], after=self.ref[cut:] + self.unit + self.after)
        self.assertTrue(any('does not end' in w for w in why)); self.assertTrue(any('past its end' in w for w in why))

    def test_a_copy_well_past_the_end_is_told(self):
        for size, far in ((3000, 1000), (6000, 10000), (12000, 25000)):
            for copy in (self.ref[20000:20000 + size], t.flip(self.ref[20000:20000 + size])):
                why = self.why(self.ref, after=self.after[:far] + copy + self.after[far:])
                self.assertTrue(any('past its end' in w for w in why), (size, far))

    def test_a_transposon_the_region_has_too_is_not(self):   # as a LINE-1 near UGT2B17
        after = self.after[:9000] + self.ref[20000:26000] + self.after[9000:]
        self.assertEqual(self.why(self.ref, after=after, common=((50000, 56000),)), []); self.assertNotEqual(self.why(self.ref, after=after), [])

    def test_an_insertion_near_the_edge_is_let_be(self): self.assertEqual(self.why(self.ref[:-1500] + dna(300) + self.ref[-1500:]), [])

    def test_a_copy_of_what_lies_before_the_region_is_not(self):
        self.assertEqual(self.why(self.ref, after=self.after[:15000] + self.before[5000:15000] + self.after[15000:]), [])

    def test_a_loss_over_the_edge_is_told(self): self.assertTrue(any('does not start' in w for w in self.why(self.ref[12000:], before=self.before[:20000])))


class Arrays(Case):
    def found(self, seq): r = self.row(seq); return t.alike(r, t.array(r.bases), self.tmp)

    def test_repeats_in_a_row_are_an_array(self):
        unit = dna(5000); start, period, copies = self.found(LEFT + ''.join(changed(unit, 0.01) for _ in range(6)) + RIGHT)
        self.assertEqual((round(period, -2), copies), (5000, 6)); self.assertLess(abs(start - 20000), 500)

    def test_scraps_that_recur_at_a_distance_are_not(self):   # as at HLA-DRB
        scrap = dna(1500); seq = ''.join(dna(18500) + scrap for _ in range(4))
        self.assertIsNotNone(t.array(seq)); self.assertIsNone(self.found(seq))


    def test_an_odd_repeat_at_the_end_changes_nothing(self):
        unit = dna(5000); odd = changed(unit[:2800], 0.02) + dna(2200)
        many = lambda n: ''.join(changed(unit, 0.005) for _ in range(n))
        self.assertEqual(self.found(LEFT + odd + many(6) + RIGHT)[2], 6)
        self.assertIn('array', [r[6] for r in self.joins(LEFT + many(6) + RIGHT, LEFT + changed(unit, 0.04) + many(6) + RIGHT)])

    def joins(self, upper, lower):
        rows = [self.row(upper, 'u'), self.row(lower, 'l')]; arrays = [t.alike(r, t.array(r.bases), self.tmp) for r in rows]; kind = t.kinds(rows, arrays, self.tmp)
        return t.joins(*rows, *arrays, *([kind[i, j] for j in range(a[2])] for i, a in enumerate(arrays)), self.tmp)

    def test_arrays_of_one_repeat_are_joined_whole_and_others_are_not(self):
        unit, other = dna(5000), dna(5050); many = lambda u, n: ''.join(changed(u, 0.005) for _ in range(n))
        kinds = lambda lower: [r[6] for r in self.joins(LEFT + many(unit, 5) + RIGHT, LEFT + lower + RIGHT)]
        self.assertIn('array', kinds(many(unit, 7))); self.assertNotIn('array', kinds(many(other, 5))); self.assertNotIn('array', kinds(t.flip(many(unit, 5))))

    def test_a_gene_finds_its_own_match_across_an_array(self):
        unit = dna(5000); many = lambda n: ''.join(changed(unit, 0.005) for _ in range(n))
        drawn = self.joins(LEFT + GENE + many(5) + RIGHT, LEFT + LIKE + many(5) + GENE + RIGHT)
        self.assertLess(self.joined(drawn, 20000, 32000), 1000); self.assertGreater(self.joined(drawn, 57000, 69000), 11000)


class Genes(Case):
    exons = [(1000, 1600), (3000, 3500), (5000, 5400), (7000, 7500)]; ref = dna(9000)

    def names(self, seq, genes=None, ref=None):
        ref = self.row(ref or self.ref, 'GRCh38#0'); genes = genes or [t.Gene('ABC1', '+', self.exons, 6500, 1)]
        return [c.gene for c in t.copies(genes, self.row(seq), self.tmp, ref)]

    def test_a_whole_copy_has_the_name_alone(self): self.assertEqual(self.names(changed(self.ref, 0.003)), ['ABC1'])
    def test_one_without_an_exon_differs(self): self.assertEqual(self.names(self.ref[:4000] + self.ref[6000:]), ['ABC1 differs'])
    def test_one_with_under_half_is_a_part(self): self.assertEqual(self.names(self.ref[:3250] + dna(5000)), ['ABC1 part'])
    def test_the_name_two_genes_share_is_not_another_genes(self):
        at = len(self.ref); genes = [t.Gene(n, '+', [(s + i * at, e + i * at) for s, e in self.exons], 6500, 1) for i, n in enumerate(('IFNA14', 'IFNA16'))]
        self.assertEqual(self.names(self.ref, genes, self.ref * 2), ['IFNA'])

    def test_a_copy_without_an_exon_is_not_the_gene_like_it_that_never_had_one(self):
        at = len(self.ref); no = lambda seq: seq[:4500] + seq[6000:]; other = changed(self.ref, 0.03)
        genes = [t.Gene('ABC1', '+', self.exons, 6500, 1), t.Gene('XYZ2', '+', [(s + at, e + at) for s, e in self.exons if s != 5000], 6500, 1)]
        self.assertEqual(self.names(no(self.ref), genes, self.ref + other), ['ABC1 differs'])

    def test_each_gene_has_its_own_name_beside_a_longer_one_like_it(self):   # as CYP21A2 beside CYP21A1P
        at = len(self.ref); other = changed(self.ref, 0.02)
        genes = [t.Gene('ABC1', '+', self.exons, 6500, 1), t.Gene('XYZ2', '+', [(800 + at, 1600 + at)] + [(s + at, e + at) for s, e in self.exons[1:-1]] + [(7000 + at, 8200 + at)], 7400, 1)]
        self.assertEqual(self.names(self.ref + other, genes, self.ref + other), ['ABC1', 'XYZ2'])
        self.assertEqual(self.names(changed(self.ref, 0.002), genes, self.ref + other), ['ABC1'])

    def test_a_short_gene_keeps_its_name_under_a_long_one_like_it(self):   # as DDT and DDTL
        at = len(self.ref); other = changed(self.ref, 0.04)
        genes = [t.Gene('DDT', '+', self.exons, 6500, 1), t.Gene('DDTL', '+', [(s + at, e + at) for s, e in self.exons[:-1]] + [(7000 + at, 8990 + at)], 7990, 1)]
        self.assertEqual(self.names(self.ref + other, genes, self.ref + other), ['DDT', 'DDTL'])
        near = self.ref[:7000] + changed(self.ref[7000:], 0.04); genes[1] = genes[1]._replace(exons=[(s + at, e + at) for s, e in self.exons[:-1]] + [(7000 + at, 8990 + at)])
        self.assertEqual(self.names(self.ref + near, genes, self.ref + near)[1], 'DDTL')

    def test_a_gene_whose_repeat_grew_keeps_its_exons(self):   # as MUC1
        unit = dna(60); repeat = lambda n: ''.join(changed(unit, 0.05) for _ in range(n)); a, b = self.ref[:3200], self.ref[3200:]
        ref = a + repeat(20) + b; exons = [(1000, 1600), (3000, 4700), (6200, 6600), (8200, 8700)]
        found = t.copies([t.Gene('ABC1', '+', exons, 7700, 1)], self.row(a + repeat(45) + b), self.tmp, self.row(ref, 'GRCh38#0'))
        self.assertEqual([len(c.exons) >= 4 for c in found], [True])

    def test_a_gene_with_an_insertion_in_an_intron_is_one_gene(self):
        self.assertEqual(self.names(self.ref[:4000] + dna(20000) + self.ref[4000:]), ['ABC1'])

    def test_a_transcript_without_its_introns_is_no_copy(self):
        self.assertEqual(self.names(dna(3000) + ''.join(self.ref[s:e] for s, e in self.exons) + dna(3000)), [])

    def test_every_copy_is_found_the_poorest_too(self):
        seq = ''.join(changed(self.ref, r) for r in (0.001, 0.002, 0.004, 0.08))
        self.assertEqual(self.names(seq), ['ABC1', 'ABC1', 'ABC1', 'ABC1-like'])

    def test_a_gene_that_runs_past_the_region_is_not_said_to_differ(self):
        self.assertEqual(self.names(self.ref, [t.Gene('ABC1', '+', self.exons, 6500, 0.3)]), ['ABC1'])

    def test_one_like_two_genes_has_what_their_names_share(self):
        other = changed(self.ref, 0.04); third = changed(self.ref, 0.09); at = len(self.ref)
        genes = [t.Gene('ABC1', '+', self.exons, 6500, 1), t.Gene('ABC2', '+', [(s + at, e + at) for s, e in self.exons], 6500, 1)]
        self.assertEqual(self.names(third, genes, self.ref + other), ['ABC-like'])


if __name__ == '__main__': unittest.main()
