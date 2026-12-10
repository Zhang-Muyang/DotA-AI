import os, struct, sys, tempfile, unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import autotest
import autotest_report as ar


def preload_file(lines):
    body = "".join(f'\tcall Preload( "{l}" )\n' for l in lines)
    return f"function PreloadFiles takes nothing returns nothing\n\n\tcall PreloadStart()\n{body}\tcall PreloadEnd( 0.0 )\n\nendfunction\n"


def snap(t, p, x=0, y=0, te=None, td=None, sc=0, c=1, al=1, name="Crystal Maiden"):
    te = t if te is None else te
    td = te if td is None else td
    return (f"S t={t} p={p} c={c} lv=5 k=1 d=2 a=0 cs=10 dn=1 nk=0 g=300 st=1 al={al} hp=50 mp=40 "
            f"x={x} y={y} sc={sc} te={te} td={td} n={name}")


class ReportTest(unittest.TestCase):
    def run_of(self, lines):
        fd, path = tempfile.mkstemp(suffix=".txt")
        with os.fdopen(fd, "w") as f:
            f.write(preload_file(lines))
        self.addCleanup(os.remove, path)
        return ar.Run(path)

    def test_parse_keeps_hero_name_with_spaces(self):
        run = self.run_of(["H t=0 v=1.57-autotest at=1 new=1 mode=ap", snap(30, 1)])
        self.assertEqual(run.header["new"], 1)
        self.assertEqual(run.snaps[0]["n"], "Crystal Maiden")
        self.assertEqual(run.snaps[0]["x"], 0)

    def test_detects_aborted_ticks_stuck_heroes_and_missing_end(self):
        lines = ["H t=0 v=x at=1 new=0 mode=ap"]
        lines += [snap(t, 1, x=500, y=500) for t in (30, 60, 90, 120)]          # pre-game wait: ignored
        lines += [snap(t, 1, x=900, y=900) for t in (300, 330, 360, 390)]       # still for 90 s
        lines += [snap(t, 7, x=t * 10, te=t, td=t - 3) for t in (30, 60)]         # 3 aborted ticks
        lines += [snap(t, 2, x=0, al=0) for t in (300, 330, 360, 390)]           # dead: not stuck
        lines += ["T t=60 main5s=12/11 shop=4/4 gank=6/5 tick=60/60"]
        run = self.run_of(lines)
        self.assertEqual(run.thread_aborts(), {7: 3})
        self.assertEqual(run.global_thread_aborts(), {"gank": 1})
        self.assertEqual([(s[0], s[2]) for s in run.stuck()], [(1, 300)])
        text = ar.report(run)
        self.assertIn("no END record", text)
        self.assertIn("p7 x3", text)

    def test_retreat_deaths_and_experiments(self):
        run = self.run_of([
            "H t=0 v=x at=1 new=0 mode=ap", snap(30, 1), snap(30, 7),
            "D t=40 v=1 k=7 lv=5 st=1 rt=2", "D t=50 v=7 k=1 lv=5 st=1 rt=40",
            "X t=60 s=0 x1=1:4 x2=1:9 x6=1:20 x7=1:3", "X t=60 s=1 x1=0:0 x2=0:0 x6=0:25 x7=0:0",
            "END t=60 w=1"])
        self.assertEqual(run.retreat_deaths(), {0: 1, 1: 0})
        self.assertEqual(run.exp_state()[0][2], (True, 9))
        text = ar.report(run)
        self.assertIn("Sentinel won", text)
        self.assertIn("| X2 keep low-HP retreat | on / 9 | off / 0 |", text)


class ReportDetailTest(unittest.TestCase):
    def test_state_share_buildings_and_split_ab(self):
        run = ReportTest.run_of(self, [
            "H t=0 base=pmv v=x at=1 ab=split mode=ap", snap(60, 1).replace(" g=300", " g=300 nw=2450").replace(" st=1", " st=1 ps=1"), snap(60, 7),
            "Q t=60 p=1 sh=1:45,9:15, it=0,0,0,0,0,0, ld=57", "Q t=60 p=7 sh=1:60, it=0,0,0,0,0,0,",
            "B t=50 o=6 k=1 u=1 n=Scourge Tower Level 1",
            "M t=20 s=0 m=1 why=2 oa=5 ea=3 op=40 ep=24", "M t=50 s=0 m=2 why=7 oa=4 ea=5 op=30 ep=40",
            "M t=56 s=0 m=0 why=0 oa=4 ea=5 op=30 ep=40",
            "F t=40 s=0 r=start n=4 op=30 ep=20", "F t=41 s=0 r=1 op=30 ep=20", "F t=45 s=0 r=end od=0 ed=1",
            "G t=30 s=0 tg=7 g1=2 g2=-1 a=40 d=12 c=1", "K t=29 s=0 p=2 r=use", "Z t=44 s=0 r=end",
            "U t=50 p=3 h=1 n=3 al=1", "V t=52 s=0 p=4 mi=2 vi=0 al=0", "D t=38 v=7 k=2 lv=5 st=1 rt=-1",
            "R t=30 s=0 r=start n=3 x=0 y=0", "R t=31 s=0 r=hold p=2",
            "X t=60 s=0 x1=1:0 x2=0:0 x4=1:3 x6=0:5 x7=1:0", "X t=60 s=1 x1=0:0 x2=1:2 x4=0:0 x6=1:6 x7=0:0"])
        self.assertEqual(run.state_share()[0], {1: 0.75, 9: 0.25})
        text = ar.report(run)
        self.assertIn("each experiment on for one random side", text)
        self.assertIn("0:50 Scourge Scourge Tower Level 1 killed by p1", text)
        self.assertIn("| X4 weighted threat count | on / 3 | off / 0 |", text)
        self.assertIn("p1 Crystal Maiden 57", text)
        self.assertIn("| 5.0 | 2450 |", text)
        self.assertIn("| 5.0 | - |", text)
        self.assertIn("- Sentinel: 1 fights, commit 1, disengage 0; deaths in fights: own 0, enemy 1", text)
        self.assertIn("- Sentinel: 1 ganks (1 with a disable), kill 1, lost a ganker 0, called off 0; smoke bought 0, used 1", text)
        self.assertIn("- Sentinel: ults held 1x, fall-backs 1", text)
        self.assertIn("- Sentinel: 1 Crystal Maiden (2450)", text)
        self.assertIn("- Sentinel: farm 0:24, group push 0:30 (numbers lead 1), defend 0:06 (enemy push 1); "
                      "enemy group pushes 1, defenders sent 1, conceded 0", text)

    def test_match_game_summary_and_record(self):
        win = ReportTest.run_of(self, [
            "H t=0 base=pmv v=x at=1 ab=match new=1 lu=2 mode=ap", snap(60, 1).replace(" g=300", " g=300 ea=900"),
            snap(60, 7).replace(" k=1 ", " k=4 ").replace(" g=300", " g=300 ea=1500"), "P t=58 s=1 p=7 st=1",
            "W t=40 s=1 p=8 st=3 o=851986 hp=90 mp=60 dh=0 pm=0", "I t=50 s=1 p=9 st=1 dh=0 o=851993 x=0 y=0",
            "Y t=55 s=1 p=7 hp=60 st=1",
            "B t=50 o=0 k=7 u=1 n=Sentinel Tower Level 1", "B t=55 o=12 k=7 u=2 n=Roshan", "END t=60 w=2"])
        m = win.match()
        self.assertEqual((m["result"], m["kills"], m["buildings_lost"], m["shutout"], m["mirrored"]),
                         ("new", (4, 1), (0, 1), True, True))
        self.assertEqual((m["earned"], m["lineup"]), ((1500, 900), 2))
        text = ar.report(win)
        self.assertIn("new AI won** without losing a building (shutout)", text)
        self.assertIn("- Scourge: 1", text.split("## Teleports (X21)")[1])
        self.assertIn("- Scourge: home trips 1 (defend 1); idle 1 (lane/push 1); tower escapes 1", text)
        loss = ReportTest.run_of(self, ["H t=0 base=pmv v=x at=1 ab=match new=0 mode=ap", snap(60, 1),
                                        snap(60, 7, name="Lina"), "END t=60 w=2"])
        self.assertEqual((loss.match()["result"], loss.match()["mirrored"]), ("old", False))
        self.assertIsNone(ReportTest.run_of(self, ["H t=0 base=pmv v=x at=1 ab=split mode=ap", snap(60, 1)]).match())
        self.assertIn("New AI record: 1-1 (0 without a result), 1 shutout", ar.match_record([win.path, loss.path]))


class AutotestMapTest(unittest.TestCase):
    def test_slots_become_one_human_eight_computers_one_neutral(self):
        w3i = open(os.path.join(ROOT, "src", "War3map.w3i"), "rb").read()
        patched = autotest.patch_w3i(w3i)
        types = autotest.player_types(patched)
        self.assertEqual(types[1], autotest.PLAYER_HUMAN)
        self.assertEqual(types[11], autotest.PLAYER_NEUTRAL)
        self.assertEqual(sorted(n for n, t in types.items() if t == autotest.PLAYER_COMPUTER), [2, 3, 4, 5, 7, 8, 9, 10])
        self.assertEqual(len(patched), len(w3i))

    def test_script_config_matches_slots(self):
        script = b"constant boolean AutoTestEnabled=false\r" + b"".join(
            b"call SetPlayerController(Player(%d),MAP_CONTROL_USER)\r" % n for n in (1, 2, 11))
        out = autotest.patch_script(script, [1, 2, 11])
        self.assertIn(b"AutoTestEnabled=true", out)
        self.assertIn(b"Player(1),MAP_CONTROL_USER", out)
        self.assertIn(b"Player(2),MAP_CONTROL_COMPUTER", out)
        self.assertIn(b"Player(11),MAP_CONTROL_NEUTRAL", out)

    def test_report_flags_host_slot_that_got_a_hero(self):
        run = ReportTest.run_of(self, ["H t=0 v=x at=1 new=0 mode=ap", snap(300, 1, c=0)])
        self.assertEqual(run.human_heroes(), [(1, "Crystal Maiden", 300)])
        self.assertIn("A/B comparison is unfair", ar.report(run))

try:
    from PIL import Image
    import tga2blp
except ImportError:
    Image = None


@unittest.skipIf(Image is None, "Pillow not installed (use .venv/bin/python)")
class BlpTest(unittest.TestCase):
    def test_round_trip_keeps_colours_and_writes_full_mip_chain(self):
        img = Image.new("RGB", (64, 32))
        img.putdata([(x * 4, y * 8, 200) for y in range(32) for x in range(64)])
        blp = tga2blp.encode(img, quality=95)
        self.assertEqual(blp[:4], b"BLP1")
        sizes = struct.unpack_from("<16I", blp, 92)
        self.assertEqual(sum(1 for s in sizes if s), 7)            # 64x32 down to 1x1
        out = tga2blp.decode(blp)
        diff = [abs(a - b) for p, q in zip(img.getdata(), out.getdata()) for a, b in zip(p, q[:3])]
        self.assertLess(sum(diff) / len(diff), 4)
        self.assertEqual(out.getextrema()[3], (255, 255))


import mpq_patch
from w3x import Archive, LARGE_SECTOR_SIZE


class MpqPatchTest(unittest.TestCase):
    def test_table_keys_match_the_mpq_format(self):
        self.assertEqual(mpq_patch.hash_string("(hash table)", 3), 0xC3AF3770)
        self.assertEqual(mpq_patch.hash_string("(block table)", 3), 0xEC83B3A3)
        data = bytes(range(256)) * 3 + b"xy"
        self.assertEqual(mpq_patch.decrypt(mpq_patch.encrypt(data, 0x1234567), 0x1234567), data)

    def test_replace_changes_only_the_script(self):
        tmp = tempfile.mkdtemp()
        self.addCleanup(lambda: [os.remove(os.path.join(tmp, f)) for f in os.listdir(tmp)] and os.rmdir(tmp))
        mpq = os.path.join(tmp, "a.mpq")
        def make(listfile):
            a = Archive.create(mpq, 16, sector_size=LARGE_SECTOR_SIZE, listfile=listfile)
            a.write("war3map.w3i", b"info" * 100)
            a.write("scripts\\war3map.j", b"function main takes nothing returns nothing\rendfunction\r" * 50)
            a.close()
            return b"HM3W" + b"\0" * 508 + open(mpq, "rb").read()
        with self.assertRaises(ValueError):                         # (listfile) written after the script
            mpq_patch.replace_script(make(True), b"x")
        original = make(False)
        new_script = b"function main takes nothing returns nothing\rcall DoNothing()\rendfunction\r" * 60
        patched = mpq_patch.replace_script(original, new_script)
        self.assertEqual(mpq_patch.verify(original, patched), [])
        m = mpq_patch.Mpq(patched)
        self.assertEqual(m.read("scripts\\war3map.j"), new_script)
        self.assertEqual(m.read("war3map.w3i"), b"info" * 100)


import pmv_build


class PmvTranslateTest(unittest.TestCase):
    def test_translates_globals_functions_locals_and_executefunc_strings(self):
        tr = pmv_build.Translator({"functions": {"HeroAiMainDecisionRoutine": "GZG", "IsUnitOrderInterruptible": "is"},
                                   "globals": {"PlayerLaneRole": "eY"},
                                   "locals": {"F": {"heroUnit": "it", "playerId": "O5"}}})
        src = 'call ExecuteFunc("HeroAiMainDecisionRoutine")\nif IsUnitOrderInterruptible(heroUnit)and PlayerLaneRole[playerId]==1 then\n'
        self.assertEqual(tr(src, "F"), 'call ExecuteFunc("GZG")\nif is(it)and eY[O5]==1 then\n')
        self.assertEqual(tr("set newLocal='A0IH'", "F"), "set newLocal='A0IH'")
        self.assertEqual(tr("heroUnit"), "heroUnit")                    # locals only inside their function

    def test_report_warns_about_uneven_autotest_teams(self):
        run = ReportTest.run_of(self, ["H t=0 v=x at=1 new=0 mode=ap", snap(30, 2), snap(30, 3), snap(30, 7)])
        self.assertEqual(run.ai_counts(), {0: 2, 1: 1})
        self.assertIn("Uneven teams", ar.report(run))


if __name__ == "__main__":
    unittest.main()
