"""Build the local Chinese reader for the four narrative documents, using the game fonts."""
import re
from pathlib import Path
from functools import lru_cache
from reportlab.lib.colors import HexColor
from reportlab.lib.pagesizes import A4
from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "output/pdf/雾港杂货铺-等我来取-审读本.pdf"
BOOKS = [
    ("剧本", "剧本", "从最后一根雪茄到第一声「老板，有吃的吗」"),
    ("分镜", "镜头与声音", "两扇窗，五十四组镜头"),
    ("九号铺的一天", "九号铺的一天", "从清晨的面包到晚班的回空车"),
    ("前因后果", "前因后果", "年表、物证和不同玩法的去向"),
]
for name, file in [("Ink", "HarborSerifSC"), ("Type", "HarborSC")]:
    pdfmetrics.registerFont(TTFont(name, str(ROOT / f"game/fonts/{file}.ttf")))
W, H = A4
L, R, TOP, BASE = 55, W - 55, H - 66, 54
B = R - L
PAPER, BLACK, FAINT = "#FBF9F3", "#1E2B2D", "#536667"
RUST, INK, WASH, RULE = "#983921", "#164747", "#EDEEE6", "#C7CBC2"
NO_START = "，、。？！：；）)]」』》’”％,.?!:;】〉"
NO_END = "《「『（【(“‘[〈"
TOKEN = re.compile(r"[A-Za-z0-9]+(?:[-–'.:/,][a-zA-Z0-9]+)*(?: (?:G|mm|s|mL)\b)?|…+|.", re.S)
SPEECH = re.compile(r"\*\*([\u4e00-\u9fff]{1,5})\*\*(（[^）]*）)?　(.+)")
LINK = re.compile(r"\[([^]]+)\]\([^)]*\)")


def plain(s):
    return LINK.sub(r"\1", s).replace("**", "").replace("　　", "　").replace(chr(96), "").strip()


@lru_cache(maxsize=32000)
def measure(s, f, z):
    return pdfmetrics.stringWidth(s, f, z)


def split(s, width, font="Ink", size=11.6):
    lines, line, length = [], [], 0
    for item in TOKEN.findall(s.strip()):
        if item.isspace() and not line:
            continue
        dl = measure(item, font, size)
        if length + dl > width - .15 and line:
            tail = []
            if item in NO_START or line[-1] in NO_END:
                while line and (not tail or tail[0] in NO_START or line[-1] in NO_END):
                    tail.insert(0, line.pop())
            if line:
                lines.append("".join(line).rstrip())
                line = tail
                length = measure("".join(tail), font, size)
            else:
                line, length = tail, measure("".join(tail), font, size)
        if not item.isspace() or line:
            line.append(item)
            length += dl
    if line and "".join(line).strip():
        lines.append("".join(line).rstrip())
    if len(lines) > 1 and measure(lines[-1], font, size) < size*2.2:
        left, right = lines[-2:]
        options = TOKEN.findall(left)
        while len(options) > 4 and measure(right, font, size) < 4.5*size:
            right = options.pop() + right
            if right[0] not in NO_START and options[-1][-1] not in NO_END:
                lines[-2:] = ["".join(options).rstrip(), right.strip()]
    return lines or [""]


def parse(file):
    src = (ROOT/"docs"/f"等我来取-{file}.md").read_text("utf-8-sig").splitlines()
    blocks = []
    pos = 0
    while pos < len(src):
        s = src[pos].strip()
        pos += 1
        if not s or s.startswith(("# ", "[")) or pos == 3:
            continue
        if s.startswith("## "):
            blocks.append(("chapter", s[3:]))
        elif s.startswith("### "):
            blocks.append(("section", s[4:]))
        elif s.startswith("|"):
            rows = []
            while True:
                row = [plain(x) for x in s.strip("|").split("|")]
                if not re.fullmatch(r"[-: ]+",row[0]):
                    rows.append(row)
                if pos >= len(src) or not src[pos].startswith("|"):
                    break
                s = src[pos]
                pos += 1
            blocks.append(("table", rows))
        elif s.startswith(">"):
            note = [plain(s[1:])]
            while pos < len(src) and src[pos].startswith(">"):
                note.append(plain(src[pos][1:]))
                pos += 1
            blocks.append(("note", note))
        elif SPEECH.fullmatch(s):
            who, act, speech = SPEECH.fullmatch(s).groups()
            blocks.append(("say", (who, (act or "") + plain(speech))))
        elif s.startswith("- "):
            blocks.append(("item", plain(s[2:])))
        elif s.startswith("**") and s.endswith("**") and s.count("**") == 2:
            blocks.append(("flag", plain(s)))
        elif s.startswith("**"):
            m = re.match(r"^\*\*([^*]+)\*\*(.*)",s)
            blocks.append(("lead", (m.group(1), plain(m.group(2)))))
        else:
            blocks.append(("text", plain(s)))
    return blocks


def widths(key, head):
    if head[0] == "镜号":
        return [39,91,140,B-270] if head[1]=="时段" else [39,109,184,B-332]
    if head[0] == "入句":
        return [64,66,183,B-313]
    if head[0] == "卷内时段":
        return [77,198,B-275]
    if len(head) == 6:
        return [84,64,53,76,115,B-392]
    if len(head) == 4:
        return [108,121,126,B-355]
    if len(head) == 3:
        a = {"人":68, "年份":91}.get(head[0],109)
        return [a,(B-a)*.49,(B-a)*.51]
    return [B*.325, B*.675]


class Reader:
    def __init__(self):
        self.pages, self.toc, self.sections = [], [], []
        self.chapter = ""
        self.key = 0
        self.y = TOP
        self.c = None
        self.stats = []

    def page(self):
        self.y = TOP
        self.pages.append([self.key, self.chapter, [], []])
        self.stats.append(0)

    def mark(self, key, title, level):
        self.pages[-1][3].append((key, title, level, self.y+13))
        if level == 1:
            self.toc.append((self.key, title, len(self.pages)+2, key))
        else:
            self.sections.append((self.key, title, len(self.pages)+2, key))

    def use(self, height, fn, *args):
        self.pages[-1][2].append((self.y, fn, args))
        self.y -= height
        self.stats[-1] = TOP-self.y
        if self.y < BASE - 1:
            raise ValueError((len(self.pages)+2, self.y, args))

    def need(self, h):
        if self.y-h < BASE:
            self.page()

    def lines(self, kind, data):
        f, z, step, gap, indent, who = "Ink",11.7,19.6,7.1,0,""
        if kind == "say":
            who, data = data
            indent, z, step, gap = 73, 12.2, 20.2, 6.4
        elif kind == "item":
            indent = 14
        elif kind == "lead":
            who, data = data
            data = who+"　"+data
        elif kind == "flag":
            f, z, step = "Type",11.3,18.5
        if self.key and kind not in ("say", "flag"):
            z, step, gap = 11.15,18.5,7.6
        ll = split(data,B-indent,f,z)
        if kind == "lead" and not ll[0].startswith(who):
            who = ""
        self.need(len(ll)*step+gap+(39 if kind=="flag" else 0))
        self.use(len(ll)*step+gap, self.draw_text, kind, ll, indent, f, z, step, who)

    def draw_text(self,y,kind,ll,indent,f,z,step,who):
        y -= z
        if kind == "say":
            self.text(L, y+.3, who, "Type",10.8,RUST)
        if kind == "item":
            self.rule(L,y+4,L+6,y+4,RUST,1.5)
        for i, s in enumerate(ll):
            if kind=="lead" and i==0 and who:
                self.text(L,y,who,"Type",z,INK)
                self.text(L+measure(who,"Type",z),y,s[len(who):],f,z,BLACK)
            else:
                color = INK if kind=="flag" else (FAINT if kind=="text" and not self.key else BLACK)
                self.text(L+indent,y,s,f,z,color)
            y -= step

    def note(self, data):
        ll = [s for line in data if line for s in split(line,B-44,"Ink",11.5)]
        h = len(ll)*19+21
        self.need(h+10)
        self.use(h+10, self.draw_note, ll, h)

    def draw_note(self,y,ll,h):
        self.rect(L,y-h,B,h,WASH)
        self.rule(L+1,y,L+1,y-h,RUST,2.2)
        for i,s in enumerate(ll):
            self.text(L+18,y-20-i*19,s,"Ink",11.5,INK)

    def table(self,rows):
        head = rows[0]
        cols = widths(self.key, head)
        def prepare(row, header):
            assert len(row)==len(cols)
            cell = []
            for j, (data, w) in enumerate(zip(row, cols)):
                f = "Type" if header or j==0 or (j==1 and head[0]=="镜号") else "Ink"
                z = 10.3 if header else 10.5
                cell.append((split(data,w-14,f,z), f, z))
            height = max(len(c[0]) for c in cell)*16+13
            return height, cell
        hh, hc = prepare(head, True)
        rr = [prepare(row,False) for row in rows[1:]]
        self.need(hh+rr[0][0]+(rr[1][0] if len(rr)>1 else 0)+10)
        self.use(hh,self.draw_row,cols,hh,hc,-1)
        for index,(h,c) in enumerate(rr):
            extra = rr[index+1][0] if index+2==len(rr) else 0
            if self.y-h-extra-11 < BASE:
                self.page()
                self.use(hh,self.draw_row,cols,hh,hc,-1)
            self.use(h,self.draw_row,cols,h,c,index)
        self.y -= 10

    def draw_row(self, y, cols, height, cells, idx):
        if idx == -1:
            self.rect(L,y-height,B,height,INK)
        elif idx%2==0:
            self.rect(L,y-height,B,height,"#F0F0E9")
        x = L
        for j,(cw,(lines,f,z)) in enumerate(zip(cols,cells)):
            color = PAPER if idx<0 else (RUST if not j else BLACK)
            for i,line in enumerate(lines):
                self.text(x+7,y-17-i*16,line,f,z,color,maxw=cw-12)
            x += cw
        if idx>=0:
            self.rule(L,y-height,R,y-height,RULE,.35)

    def layout(self):
        for k, (file, label, hint) in enumerate(BOOKS):
            self.key, self.chapter = k,""
            self.page()
            self.mark(f"b{k}",label,0)
            self.use(59,self.draw_section,label,hint)
            blocks = parse(file)
            for idx,(typ, obj) in enumerate(blocks):
                if typ in ("chapter","section"):
                    is_ch = typ=="chapter"
                    is_table = idx+1<len(blocks) and blocks[idx+1][0]=="table"
                    h = 50 if is_ch else 39
                    self.need(h+(273 if is_table else 100))
                    if is_ch:
                        self.chapter = obj
                        if self.y>=TOP-1 or not self.pages[-1][1]:
                            self.pages[-1][1] = obj
                        self.mark(f"s{len(self.toc)}",obj,1)
                    self.use(h, self.draw_heading, obj, is_ch)
                elif typ == "note":
                    self.note(obj)
                elif typ == "table":
                    self.table(obj)
                else:
                    self.lines(typ,obj)

            if file == "分镜":
                self.need(217)
                self.use(217,self.draw_clip)

    def draw_clip(self,y):
        self.text(L,y-32,"同一卷带子的四种长度","Type",13.4,RUST)
        x0 = L+105
        ratio = (B-115)/70
        for t in (0,10,20,30,40,47,60,70):
            x = x0+t*ratio
            self.rule(x,y-64,x,y-178,RULE,.45)
            self.text(x-4,y-59,str(t),"Type",9,FAINT)
        for idx, (name,a,b) in enumerate([("馆藏原卷",0,70),("术后练习",0,47),("末段复检",40,47),("对街广告",43,47)]):
            yy=y-88-27*idx
            self.text(L,yy,f"{name}   {b-a} 秒","Type",10.3,INK)
            self.rect(x0+a*ratio,yy,(b-a)*ratio,10,INK if idx<2 else RUST)
            if not idx:
                self.rect(x0+47*ratio,yy,23*ratio,10,"#789592")
                self.text(x0+49*ratio,yy+.6,"另机拍的工作记录","Type",9,PAPER)
        self.text(L,y-202,"时间沿原卷走。复检保留亮灯和碰响，广告只从弯腰开始。","Ink",10.5,FAINT)

    def text(self,x,y,s,f="Type",z=10,col=BLACK,align="left",maxw=None):
        w = measure(s,f,z)
        if maxw is not None and w>maxw+.05:
            raise ValueError(("width",s,w,maxw))
        if align == "right":
            x -= w
        if x+w > W-19 or x < 19 or y < 21 or y > H-17:
            raise ValueError(("bounds",s,x,y,w))
        self.c.setFont(f,z)
        self.c.setFillColor(HexColor(col))
        self.c.drawString(x,y,s)

    def rect(self,x,y,w,h,col):
        self.c.setFillColor(HexColor(col))
        self.c.rect(x,y,w,h,fill=1,stroke=0)

    def rule(self,x,y,x2,y2,col=RULE,wt=.55):
        self.c.setStrokeColor(HexColor(col))
        self.c.setLineWidth(wt)
        self.c.line(x,y,x2,y2)

    def draw_heading(self,y,title,ch):
        if ch:
            self.rule(L,y-5,R,y-5)
            self.text(L,y-32,title,"Ink",18.3,INK)
        else:
            self.text(L,y-23,title,"Type",13.4,RUST)

    def draw_section(self,y,title,hint):
        self.text(L,y-22,title,"Ink",23,INK)
        self.text(R,y-22,hint,"Type",10,FAINT,"right")
        self.rule(L,y-36,R,y-36,INK,.7)

    def cover(self):
        self.rect(0,0,W,H,PAPER)
        self.rule(L,H-82,R,H-82,INK,.8)
        self.text(L,H-69,"雾 港 杂 货 铺","Type",14,INK)
        self.text(R,H-69,"叙事与玩法审读本    /    01","Type",10.7,FAINT,"right")
        self.text(L-1,H-195,"等 我 来 取","Ink",51,BLACK)
        self.text(L+2,H-240,"两个人记得同一个下雨的下午，相差二十九岁。","Ink",14.3,FAINT)
        # Paper-cut harbour elevation. One of the lights is occluded by the repair.
        self.rect(L,208,B,291,"#DBE4DF")
        def path(pts,col):
            p = self.c.beginPath()
            p.moveTo(*pts[0])
            for pt in pts[1:]:
                p.lineTo(*pt)
            p.close()
            self.c.setFillColor(HexColor(col))
            self.c.drawPath(p,fill=1,stroke=0)
        for n in range(91):
            x = L+4+((n*41)%465)
            y = 303+((n*23)%195)
            self.rule(x,y,x-4,y-13-(n%8),"#B5C9C7",.4)
        self.rect(L,208,B,87,"#92ABA8")
        for i in range(90):
            x=L+((i*43)%440)
            self.rule(x,211+(i*13)%81,x+9+(i*23)%31,211+(i*13)%81,"#BDD0C9",.35)
        for n in range(17):
            x = L + 29*n
            h = 10 + (n*67)%38
            self.rect(x,295,17,h,"#A8BAB5")
            self.rect(x+8,295,3,h+6,"#A8BAB5")
        for x in (L+100,L+345):
            path([(x-16,277),(x-9,390),(x+8,390),(x+16,277)],INK)
            self.rect(x-24,365,48,8,BLACK)
            self.rect(x-2,385,4,36,BLACK)
            self.c.setFillColor(HexColor("#B44327"))
            self.c.circle(x,423,11,fill=1,stroke=0)
        self.rect(L,349,B,16,INK)
        self.rect(L,360,B,4,BLACK)
        for n in range(16):
            x = L+n*30
            self.rule(x,364,x,372,INK,1)
        self.rule(L,372,R,372,INK,1)
        path([(L+345,499),(R,499),(R,393),(L+363,388),(L+345,374)],"#3F5857")
        self.rule(L+348,495,L+348,386,"#718B87",.8)
        for x in (L+367,L+445):
            self.c.setFillColor(HexColor("#C9D0BF"))
            self.c.circle(x,475,2.6,fill=1,stroke=0)
        self.text(L,145,"剧本    /    文字分镜    /    经营与夜探    /    前因后果","Type",12.1,INK)
        self.rule(L,112,R,112)
        self.text(L,85,"西巷九号     ·     槐树街桥脚小卖部","Ink",11.6,FAINT)
        self.text(R,85,"依据设计稿 v0.19.0 及已确认的取舍","Type",9.6,FAINT,"right")
        self.c.showPage()

    def front(self):
        self.rect(0,0,W,H,PAPER)
        self.c.bookmarkPage("contents")
        self.c.addOutlineEntry("目录","contents",0)
        self.text(L,H-79,"目  录","Ink",25,INK)
        self.text(R,H-76,"点题目翻页    /    点页眉回到这里","Type",9.5,FAINT,"right")
        self.rule(L,H-98,R,H-98,INK,.8)
        for index,title,num,anchor in self.sections:
            left = L if index in (0,2) else L+B*.52
            right = left+B*.467
            y = H-(144 if index<2 else 502)
            self.text(left,y,title,"Ink",16,INK)
            self.text(right,y,str(num).zfill(2),"Type",12.5,RUST,"right")
            self.link(anchor,left,y-4,right,y+20)
            y -= 10
            self.rule(left,y,right,y)
            for _,sub,n,key in (e for e in self.toc if e[0]==index):
                y -= 22.1
                self.text(left,y,sub,"Type",10.7,BLACK,maxw=right-left-22)
                self.text(right,y,str(n).zfill(2),"Type",9.8,FAINT,"right")
                self.link(key,left,y-4,right,y+14)
        self.rule(L,143,R,143)
        self.text(L,117,"读到哪一层","Type",11,RUST)
        self.text(L,93,"前两部分按人物和镜头读。后两部分含结局、经营账例与尚待实现的分支。","Ink",11.3,BLACK)
        self.text(L,73,"正文里的动作和条件供编剧与制作核对。游戏画面只保留人物说出口的话与眼前的实物。","Ink",10.9,BLACK)
        self.c.showPage()

    def link(self,key,x,y,u,v):
        self.c.linkRect("",key,(x,y,u,v),relative=0,thickness=0)

    def save(self,path):
        self.c = canvas.Canvas(str(path), pagesize=A4, invariant=True)
        self.c.setCreator("Fog Harbor")
        self.c.setAuthor("雾港杂货铺")
        self.c.setTitle("雾港杂货铺 · 等我来取")
        self.c.setSubject("剧本、文字分镜、经营与夜探、前因后果")
        self.cover()
        self.front()
        for n,(k,title,commands,marks) in enumerate(self.pages,3):
            self.rect(0,0,W,H,PAPER)
            for anchor,label,level,top in marks:
                self.c.bookmarkPage(anchor,fit="FitH",top=top)
                self.c.addOutlineEntry(label,anchor,level,closed=(level==0))
            self.text(L,H-37,"雾港杂货铺    /    等我来取","Type",9,INK)
            self.text(R,H-37,"    ·    ".join(filter(None,(BOOKS[k][1],title))),"Type",9,FAINT,"right")
            self.rule(L,H-47,R,H-47)
            self.link("contents",L,H-47,R,H-24)
            for y, fn, args in commands:
                fn(y,*args)
            self.rule(L,43,R,43)
            self.text(L,26,"西巷九号    /    审读本","Type",8.6,FAINT)
            self.text(R,26,str(n).zfill(2)+"    /    "+str(len(self.pages)+2),"Type",9,INK,"right")
            self.c.showPage()
        self.c.save()


if __name__ == "__main__":
    DEST.parent.mkdir(exist_ok=True,parents=True)
    reader = Reader()
    reader.layout()
    reader.save(DEST)
    print("pages",len(reader.pages)+2,"chapters",len(reader.toc))
    print("sparse",[(i+3,round(h)) for i,h in enumerate(reader.stats) if h<(TOP-BASE)*.64])
