"""复用审查时的固定路线，在本版新档独立跑首周与整月。不覆盖原始基线。"""
import csv
import json
import os
import statistics
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
from tools.play import GAME, find_engine

SRC = HERE.parent / "economy-audit"

# 以同一首周的存档做分支。开门前最多做一件成品，手套允许先裁一块布贴。
CRAFT = '''const Craft=preload("res://shop/handcraft.gd")

func make_one(s,kind:String)->bool:
	var q:=Craft.quote(s,kind,true)
	if q.error!="" or q.missing: return false
	var ids:=[]
	if Craft.make(s,kind,true,q.ticket,ids)!="": return false
	check(ids.size()==1 and s.inv.items[ids[0]].kind==kind,"手作实物")
	return true

func craft_route(s)->String:
	if not s.bench.available(s) or not Craft.known(s): return ""
	for key in ["flashlight","gloves","kit","packaging","patch"]:
		if s.inv.count_kind(key)>0: continue
		if key=="gloves" and s.inv.count_kind("cord")>0 and s.inv.count_kind("patch")==0:
			make_one(s,"patch")
		if make_one(s,key):
			unload(s)
			return key
	unload(s)
	return ""

'''


def replace_once(source, old, new):
    if source.count(old) != 1:
        raise ValueError("审查脚本入口已改变，请重新核对 " + old)
    return source.replace(old, new, 1)


def run(script, directory):
    env = dict(os.environ, APPDATA=str(directory), LOCALAPPDATA=str(directory))
    p = subprocess.run([find_engine(), "--headless", "--path", GAME, "--script", script],
                       env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       encoding="utf-8", timeout=360)
    issues = [line for line in p.stdout.splitlines() if "ERROR:" in line or line.startswith("FAIL ")]
    if issues or p.returncode:
        raise RuntimeError(issues[:6] or p.stdout[-1000:])
    return p.stdout.splitlines()


def extract(log, key):
    return [json.loads(line[len(key):]) for line in log if line.startswith(key)]


def table(name, rows):
    with (SRC / "results" / (name + ".csv")).open(encoding="utf-8-sig") as f:
        fields = next(csv.reader(f))
    with (HERE / (name + ".csv")).open("w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(fields)
        w.writerows(rows)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder:
        tmp = Path(folder)
        week = run(SRC / "week.gd", tmp)
        results = []
        for key, seed, jobs, *detail in extract(week, "DATA "):
            if key == "week":
                samples, result, days, income, paid, minimum, omitted = detail
                results.append([seed, samples, jobs, result["upgrade"], result["cash"], days, income, paid, minimum, omitted])
        table("week", results)
        for opt in ((False,False),(True,False),(False,True),(True,True)):
            group = [r for r in results if tuple(r[1:3])==opt]
            print("week", opt, sum(r[3]>0 for r in group), statistics.mean(r[6] for r in group), flush=True)
        # 新版已有正式招徕规则，不再叠加旧审查中的临时模拟客人。
        source = (SRC / "month.gd").read_text(encoding="utf-8")
        source = replace_once(source, "for variant in [1,2,3,4,5,6,7,31,32,33,34,35,36,37,38,39,40,41,42]:",
                              "for variant in [1,2,3,4,5,6,7]:")
        source = replace_once(source, "func tag(", CRAFT + "func tag(")
        source = replace_once(source, '"plain","sale","meal","fan","bag"', '"plain","sale","meal","fan","bag","craft"')
        source = replace_once(source, '["meal","fan","bag"]', '["meal","fan","bag","craft"]')
        source = replace_once(source, 'var extra:int=s.day.cash-opening',
                              'if policy=="craft": label=craft_route(s)\n\t\tvar extra:int=s.day.cash-opening')
        source = replace_once(source, "super.counter(s,commissions)", '''var held:=s.inv.owned()
	super.counter(s,commissions)
	if route in ["craft","meal"]:
		var all_sold:=held.filter(func(i):return not s.inv.items.has(i.id))
		var made:=all_sold.filter(func(i):return i.origin=="手作台")
		print("SOLD ",JSON.stringify([s.draw_seed,route,date,s.day.cash-start,all_sold.map(func(i):return i.kind),made.map(func(i):return i.kind)]))''')
        script = tmp / "month.gd"
        script.write_text(source,encoding="utf-8")
        rows = run(script,tmp)
        days = extract(rows, "DATA ")
        haul = extract(rows, "HAUL ")
        table("month", [r[:-1]+[r[-1]["hunger"],r[-1]["thirst"],"、".join(r[-1]["causes"])] for r in days])
        table("rank", extract(rows,"SIZE "))
        table("haul", [r[:-1]+["、".join(r[-1])] for r in haul])
        sales = extract(rows, "SOLD ")
        with (HERE / "sales.csv").open("w", encoding="utf-8-sig", newline="") as f:
            w = csv.writer(f)
            w.writerow(["种子","策略","日期","柜台收款","当日实际售出","其中手作台出品"])
            w.writerows([r[:4]+["、".join(r[4]), "、".join(r[5])] for r in sales])
        for policy in ["meal", "craft"]:
            group = [r for r in sales if r[1]==policy]
            print("sold", policy, len(group), len({item for r in group for item in r[4]}),
                  sum(len(r[5]) for r in group), statistics.mean(r[3] for r in group))
        for k in range(1,8):
            sample = [r for r in haul if r[1]=="tier"+str(k)]
            assert len(sample)==48
            print(k,sum(r[6] for r in sample),sum(r[5] for r in sample),sum(r[6]>0 for r in sample),sum(r[7]==0 for r in sample),statistics.mean(r[7] for r in sample))
        for name in ("meal","fan","bag","craft"):
            group = [r for r in days if r[1]==name]
            print(name, sum(r[8]>=3 and r[2]==30 for r in group), statistics.mean(r[5] for r in group),sum(r[11]+r[12] for r in group)/16)
