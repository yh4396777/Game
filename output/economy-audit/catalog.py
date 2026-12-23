"""独立核对基础目录、最高级配方、固定路线销量和图纸组合的材料成本。"""
import csv
import json
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game"


def data(name):
    return json.loads((GAME / "data" / (name + ".json")).read_text(encoding="utf-8-sig"))


def table(file, key):
    text = (GAME / "shop" / file).read_text(encoding="utf-8-sig")
    raw = text.split("const " + key + " ", 1)[1] if "const " + key + " " in text else text.split("const " + key + ":=", 1)[1]
    # 这三张表目前是 JSON 兼容的 GDScript 字典常量。只读第一段字典。
    return json.JSONDecoder().raw_decode(raw[raw.index("{"):])[0]


def audit(folder):
    goods = data("items")
    bins = data("night")["bins"]
    plans = table("facility_catalog.gd", "PLANS")
    lines = table("facility_catalog.gd", "LINES")
    prices = table("supplies.gd", "STOCK")
    for line in plans.pop("tailor")[4]:
        lines.pop(line)
    with (folder / "haul.csv").open(encoding="utf-8-sig") as f:
        sales = Counter(k for row in list(csv.reader(f))[1:] if row[1] == "meal"
                        for k in row[-1].split("、") if k)
    with (folder / "products.csv").open(encoding="utf-8-sig") as f:
        products = {row[0]: row[2] for row in list(csv.reader(f))[1:]}
    assert set(products) == {k for spec in lines.values() for k in spec[1]}
    with (folder / "items.csv").open("w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow("编号 基础名称 标签 夜探容器配置引用_非必出 设施产出 设备配方消耗_含升级 建造图纸材料 普通配送价_空值无 补餐路线昨夜新货次日柜台总销量".split())
        for k, entry in goods.items():
            rooms = [room for room,b in bins.items() if any(k in b.get(attr, [])
                     for attr in ("stock","fixed","chance","supply","local","parts"))]
            use = [name for name,spec in lines.items() if k in spec[0]]
            build = [p[0] for p in plans.values() if k in p[3]]
            w.writerow([k,entry["name"],"、".join(entry["tags"]),"、".join(rooms),
                        products.get(k,""),"、".join(use),"、".join(build),prices.get(k,""),sales[k]])
    # 使用当前基础配方。培养设备二、三级每批额外产一、两份谷物。
    def cost(needs):
        return sum(n*prices[k] for k,n in needs.items())
    with (folder / "grain.csv").open("w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow("培养设备级别 成品 播种批数 产粮 加工批数 产成品 谷种及水总支出 同量成品配送货价 比直接购入节省_未摊运费设备时间 加工设备占用夜数".split())
        crop = lines["grain"]
        for tier in (1,2,3):
            for name in ("meal","bread","beer"):
                needs, out, days = lines[name]
                cycles = needs["grain"]
                grain = (crop[1]["grain"] + tier - 1) * cycles
                batches = grain // needs["grain"]
                units = out[name] * batches
                expenses = cost(crop[0])*cycles + cost({k:v for k,v in needs.items() if k!="grain"})*batches
                buying = prices[name]*units
                w.writerow([tier,goods[name]["name"],cycles,grain,batches,units,expenses,buying,buying-expenses,days*batches])
    print(len(goods), "items,", len(plans), "plans,", len(lines), "recipes,", sum(sales.values()), "sold")


if __name__ == "__main__":
    audit(HERE / "results")
