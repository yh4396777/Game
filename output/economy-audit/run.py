"""在仓库根目录执行 py -3 output/economy-audit/run.py。只用内存新档。"""
import csv
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT))
from tools.play import GAME, find_engine


def write(folder, name, fields, rows):
    with (folder / (name + ".csv")).open("w", encoding="utf-8-sig", newline="") as f:
        table = csv.writer(f)
        table.writerow(fields.split())
        for row in rows:
            assert len(row) == len(fields.split()), (name, row)
            table.writerow(row)


def export(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    def lines(name):
        return (raw / (name + ".log")).read_text(encoding="utf-8").splitlines()

    def read(name, prefix="DATA "):
        return [json.loads(line[len(prefix):]) for line in lines(name) if line.startswith(prefix)]

    week, daily, offers = [], [], []
    for key, seed, jobs, *detail in read("week"):
        if key == "week":
            samples, result, days, income, paid, minimum, omitted = detail
            week.append([seed, samples, jobs, result["upgrade"], result["cash"], days, income, paid, minimum, omitted])
        elif key == "sign":
            day, options = detail
            for op in options:
                offers.append([seed, jobs, day, *[op[k] for k in "kind qty mode ad change units miss tomorrow".split()]])
    write(out,"week","种子 主动送样 额外委托 首升日_0未升 第9晨余额 柜台收款天数 柜台收款 送样收款 开门前最低金额 有缺货而小结未报的天数",week)
    write(out,"sign","种子 额外委托 日期 货品 主柜件数 价牌 招来顾客 全柜收款 本品售出 本品缺货 次日行情百分点",offers)
    for row in read("month"):
        risk = row[-1]
        daily.append(row[:-1]+[risk["hunger"],risk["thirst"],"、".join(risk["causes"])])
    write(out,"month","种子 策略 日期 挂牌或试机状态 期初 柜台收款 升级支出 次晨或终止余额 店级 缺货次数 补餐支出 试机交易净收支_不含签收 次晨港口签收 饥饿累计 口渴累计 终止原因",daily)
    write(out,"rank","种子 日期 假设店级_31至42是三级实验 可售库存 名单人数 接待人数 柜台收款",read("month","SIZE "))
    write(out,"haul","种子 路线 营业日 店级 昨晚新入库件数 今晨同品可售件数 新货售出件数 柜台总收款 售出的新货",
          [row[:-1]+["、".join(row[-1])] for row in read("month","HAUL ")])
    write(out,"cups","店级 杯数 尽量整批 价牌 种子 招客 招客成交 点名杯子 成交笔数 售出件数 实收 缺货次数 次日行情百分点",
          [r[:-1]+[r[-1][k] for k in "ad ad_sold visits deals units cash miss tomorrow".split()] for r in read("placard")])
    products=[]
    for row in read("links"):
        row[1]={"rainwater":"雨水","raw":"原水","distilled":"蒸馏水","water":"瓶装水"}.get(row[0],row[1])
        products.append(["、".join(dict.fromkeys(x)) if isinstance(x,list) else x for x in row])
    write(out,"products","品类 名称 产出设施 直接再加工 点名散客品类 送样目录 伙伴周期批购 外港 普通配送单价_0无",products)
    write(out,"production","自净原水 经管间隔_夜 全线暂停口粮数_0不限 实验夜数 图纸费 整单材料费_不含运费 启动批次 领取批次 口粮产量 已产口粮材料成本 余粮 余水 余原水",read("production","CASE "))
    (out / "links.txt").write_text("\n".join(lines("links"))+"\n",encoding="utf-8")


if __name__=="__main__":
    from tempfile import TemporaryDirectory
    from catalog import audit
    exe=find_engine()
    with TemporaryDirectory() as tmp:
        for case in ("week","placard","links","production","month"):
            print(case,flush=True)
            p=subprocess.run([exe,"--headless","--path",GAME,"--script",HERE/(case+".gd")],
                             text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             encoding="utf-8",timeout=300)
            if p.returncode or "ERROR:" in p.stdout or "FAIL " in p.stdout:
                raise RuntimeError(p.stdout[-3000:])
            (Path(tmp)/(case+".log")).write_text(p.stdout,encoding="utf-8")
        export(Path(tmp),HERE/"results")
        audit(HERE/"results")
