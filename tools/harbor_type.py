"""Build Quay Stencil from bundled OFL lettering. Needs fonttools and skia-pathops."""
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.subset import Subsetter
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.transformPen import TransformPen
import pathops

FONTS = Path(__file__).resolve().parents[1] / 'game' / 'fonts'
# Large display sizes only. Keep the book face for small text and as full CJK fallback.
DISPLAY = """雾港杂货铺码头营业开店打烊准备睡觉收银台架起薄柜工业净水设备设施建筑
扩建确认报告设置街区舆图旧城雨巷公寓轮渡餐厅南堤仓库停产机厂厦商场废线夜市
拆北岸中继站云庭会所背包随身装备第日晴天高温浓暴酸春夏秋冬雪风游玩继续游戏
新的故事退出返回委托清单订购供应管理生产商品专用日志电话邮件掌上终端调度台
永久蓝图陈列主副已解锁收纳库存摆放配送运输到货生产材料和配方能源冷藏检测
最后一根屋顶街坊生意顾客交易取出发沿路步行回家临时箱港湾地区记录
0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"""
font = TTFont(FONTS / 'HarborSerifSC.ttf', recalcTimestamp=False)
license_text = (FONTS / 'Serif-OFL.txt').read_text(encoding='utf-8')
subset = Subsetter()
subset.populate(text=DISPLAY)
subset.subset(font)
glyphs = font.getGlyphSet()
for code, name in sorted(font.getBestCmap().items()):
    if code <= 32:
        continue
    shape = pathops.Path()
    width, _ = font['hmtx'][name]
    # Narrow sign lettering with a very slight forward rake.
    glyphs[name].draw(TransformPen(shape.getPen(), (.9, 0, .038, 1, 24, 0)))
    if not len(shape):
        continue
    mask = pathops.Path()
    # Oblique stencil bridges, offset for the two large title glyphs.
    offset = {'雾': 32, '港': -15, '杂': 22, '货': 0, '铺': -27}.get(chr(code), 0)
    for x, y, reach in [(160, 468, 322), (650, 84, 260)]:
        x = x * width / 1000 + offset
        reach = reach * width / 1000
        mask.moveTo(x, y)
        mask.lineTo(x + reach, y + 48)
        mask.lineTo(x + reach, y + 69)
        mask.lineTo(x, y + 21)
        mask.close()
    cut = pathops.op(shape, mask, pathops.PathOp.DIFFERENCE, clockwise=True)
    pen = TTGlyphPen(None)
    cut.draw(pen)
    glyph = pen.glyph()
    glyph.recalcBounds(font['glyf'])
    font['glyf'][name] = glyph
    font['hmtx'][name] = (round(width * .975), glyph.xMin)
font['name'].names = []
for key, text in {0: license_text.splitlines()[0], 1: 'Quay Stencil', 2: 'Regular',
        3: 'FogHarbor:QuayStencil:1.0', 4: 'Quay Stencil', 5: 'Version 1.0',
        6: 'QuayStencil', 13: 'SIL Open Font License 1.1. See Serif-OFL.txt.',
        14: 'https://openfontlicense.org'}.items():
    font['name'].setName(text, key, 3, 1, 0x409)
font.save(FONTS / 'QuayStencil.ttf')
