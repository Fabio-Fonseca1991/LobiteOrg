"""Layout helpers for the product's PDF guides (reportlab): one look for every guide.

A guide script imports this module, calls the helpers in reading order (they append to one story) and ends with build().
The look is the one of the hands-on migration guide: blue «click path» boxes, green «you should see» boxes, amber
«watch out» boxes, grey command blocks. Needs reportlab and Pillow (pip install --user reportlab pillow) and Windows fonts.
"""
import re
from xml.sax.saxutils import escape

from PIL import Image as PilImage
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.pdfmetrics import registerFontFamily
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (BaseDocTemplate, CondPageBreak, Flowable, Frame, Image, KeepTogether, PageBreak,
                                PageTemplate, Paragraph, Spacer, Table, TableStyle)
from reportlab.platypus.tableofcontents import TableOfContents

F = "C:/Windows/Fonts/"
pdfmetrics.registerFont(TTFont("UI", F + "segoeui.ttf"))
pdfmetrics.registerFont(TTFont("UIB", F + "segoeuib.ttf"))
pdfmetrics.registerFont(TTFont("UII", F + "segoeuii.ttf"))
pdfmetrics.registerFont(TTFont("UIZ", F + "segoeuiz.ttf"))
pdfmetrics.registerFont(TTFont("Mono", F + "consola.ttf"))
pdfmetrics.registerFont(TTFont("MonoB", F + "consolab.ttf"))
registerFontFamily("UI", normal="UI", bold="UIB", italic="UII", boldItalic="UIZ")
registerFontFamily("Mono", normal="Mono", bold="MonoB", italic="Mono", boldItalic="MonoB")

INK = colors.HexColor("#1f2933")
ACC = colors.HexColor("#0b5cad")
MUTED = colors.HexColor("#5b6773")
CODEBG = colors.HexColor("#f3f5f7")
LINE = colors.HexColor("#d5dbe1")
OKBG, OKLN = colors.HexColor("#eaf6ee"), colors.HexColor("#2e8b57")
WARNBG, WARNLN = colors.HexColor("#fff6e5"), colors.HexColor("#b86e00")
CLICKBG = colors.HexColor("#eef4fb")
TIPBG, TIPLN = colors.HexColor("#f4f0fb"), colors.HexColor("#6b4fbb")

MARGIN = 18 * mm
W = A4[0] - 2 * MARGIN  # text width

body = ParagraphStyle("body", fontName="UI", fontSize=9.5, leading=13.5, textColor=INK, spaceAfter=5)
small = ParagraphStyle("small", parent=body, fontSize=8.5, leading=11.5, textColor=MUTED)
h1 = ParagraphStyle("h1", fontName="UIB", fontSize=17, leading=21, textColor=ACC, spaceBefore=4, spaceAfter=8)
h2 = ParagraphStyle("h2", fontName="UIB", fontSize=12, leading=15, textColor=INK, spaceBefore=10, spaceAfter=4)
h3 = ParagraphStyle("h3", fontName="UIB", fontSize=10, leading=13, textColor=ACC, spaceBefore=6, spaceAfter=2)
codest = ParagraphStyle("code", fontName="Mono", fontSize=7.8, leading=10.4, textColor=INK, wordWrap="CJK")
outst = ParagraphStyle("out", parent=codest, textColor=colors.HexColor("#3d4852"))
cell = ParagraphStyle("cell", parent=body, fontSize=8.5, leading=11, spaceAfter=0)
cellb = ParagraphStyle("cellb", parent=cell, fontName="UIB")
bullet = ParagraphStyle("bullet", parent=body, leftIndent=12, bulletIndent=2, spaceAfter=2)
num = ParagraphStyle("num", parent=body, leftIndent=16, bulletIndent=0, spaceAfter=2)
title = ParagraphStyle("title", fontName="UIB", fontSize=26, leading=31, textColor=ACC, spaceAfter=10)
sub = ParagraphStyle("sub", fontName="UI", fontSize=12.5, leading=17, textColor=MUTED, spaceAfter=6)
caption = ParagraphStyle("caption", parent=small, fontSize=8, leading=10.5, spaceBefore=3, spaceAfter=0)

story = []
_keys = [0]


def P(t, st=body):
    story.append(Paragraph(t, st))


def H1(t):
    """A chapter: starts on a new page, goes into the contents and the PDF's bookmarks."""
    story.append(PageBreak())
    story.append(Paragraph(t, h1))


def H2(t):
    story.append(CondPageBreak(38 * mm))
    story.append(Paragraph(t, h2))


def HEAD(t):
    """A heading that looks like H2 but stays out of the contents and the bookmarks (for the pages before chapter 0)."""
    story.append(Paragraph(t, ParagraphStyle("head", parent=h2)))


def H3(t):
    story.append(CondPageBreak(22 * mm))
    story.append(Paragraph(t, h3))


def B(items, st=bullet):
    for it in items:
        story.append(Paragraph(it, st, bulletText="•"))


def N(items, start=1):
    for i, it in enumerate(items, start):
        story.append(Paragraph(it, num, bulletText=f"{i}."))


def SP(h=4):
    story.append(Spacer(1, h))


def NEWPAGE():
    story.append(PageBreak())


def ROOM(height_mm):
    """Start a new page here unless this much room is left: keeps a lead-in sentence with the block it introduces."""
    story.append(CondPageBreak(height_mm * mm))


def _mono(text, style):
    out = []
    for ln in escape(text.rstrip("\n")).split("\n"):
        out.append(re.sub(r"(?:^ +| {2,})", lambda m: "&nbsp;" * len(m.group()), ln))
    return Paragraph("<br/>".join(out) if out else "&nbsp;", style)


def _block(text, label, style, bg, chunk=45):
    rows = []
    lines = text.rstrip("\n").split("\n")
    for i in range(0, len(lines), chunk):  # in chunks, so that a long block can break across pages
        content = [_mono("\n".join(lines[i:i + chunk]), style)]
        if i == 0 and label:  # the label travels with the first chunk: never alone at the bottom of a page
            content.insert(0, Paragraph(f"<font color='#5b6773'>{escape(label)}</font>",
                                        ParagraphStyle("l", parent=small, fontSize=7.5, leading=9, spaceAfter=3)))
        rows.append([content])
    t = Table(rows, colWidths=[W])
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), bg), ("BOX", (0, 0), (-1, -1), 0.5, LINE),
        ("LEFTPADDING", (0, 0), (-1, -1), 6), ("RIGHTPADDING", (0, 0), (-1, -1), 6),
        ("TOPPADDING", (0, 0), (-1, -1), 2), ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
    ]))
    story.append(t)
    SP(6)


def CODE(text, label=None):
    """A command to type (grey block)."""
    _block(text, label, codest, CODEBG)


def OUT(text, label="What the terminal prints"):
    """What a command printed (white block with a label)."""
    _block(text, label, outst, colors.white)


def BOX(kind, title_, lines):
    bg, ln = {"ok": (OKBG, OKLN), "warn": (WARNBG, WARNLN), "click": (CLICKBG, ACC), "tip": (TIPBG, TIPLN)}[kind]
    content = [Paragraph(f"<b>{title_}</b>", ParagraphStyle("bt", parent=cell, textColor=ln))]
    n = 0
    for l in lines:
        if l.startswith("§"):       # plain line, no bullet
            content.append(Paragraph(l[1:], cell))
        elif l.startswith("#"):     # numbered step
            n += 1
            content.append(Paragraph(l[1:], ParagraphStyle("bn", parent=cell, leftIndent=13), bulletText=f"{n}."))
        else:
            content.append(Paragraph(l, ParagraphStyle("bb", parent=cell, leftIndent=9), bulletText="•"))
    t = Table([[content]], colWidths=[W])
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), bg), ("LINEBEFORE", (0, 0), (0, -1), 3, ln),
        ("LEFTPADDING", (0, 0), (-1, -1), 9), ("RIGHTPADDING", (0, 0), (-1, -1), 8),
        ("TOPPADDING", (0, 0), (-1, -1), 5), ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
    ]))
    story.append(KeepTogether(t))
    SP(6)


def TABLE(head, rows, widths, font=None, tight=False):
    hashead = any(head)
    st, stb = cell, cellb
    if font:
        st = ParagraphStyle("cs", parent=cell, fontSize=font, leading=font + 2.4)
        stb = ParagraphStyle("csb", parent=st, fontName="UIB")
    data = ([[Paragraph(h, stb) for h in head]] if hashead else []) + [[Paragraph(x, st) for x in r] for r in rows]
    t = Table(data, colWidths=[w * W for w in widths], repeatRows=1 if hashead else 0)
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#e6ecf2") if hashead else colors.white),
        ("GRID", (0, 0), (-1, -1), 0.4, LINE), ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("LEFTPADDING", (0, 0), (-1, -1), 5), ("RIGHTPADDING", (0, 0), (-1, -1), 5),
        ("TOPPADDING", (0, 0), (-1, -1), 2 if tight else 3), ("BOTTOMPADDING", (0, 0), (-1, -1), 2.5 if tight else 4),
    ]))
    story.append(t)
    SP(8)


def FIG(file, text, width_mm=None):
    """A screenshot with its caption, kept on one page."""
    with PilImage.open(file) as im:
        ratio = im.height / im.width
    w = min(W, (width_mm or 174) * mm)
    img = Image(str(file), width=w, height=w * ratio)
    img.hAlign = "LEFT"
    story.append(KeepTogether([img, Paragraph(text, caption)]))
    SP(8)


class _Tick(Flowable):
    """An empty square to tick with a pen."""

    def __init__(self, size=3.4 * mm):
        super().__init__()
        self.size = size

    def wrap(self, aw, ah):
        return self.size, self.size

    def draw(self):
        self.canv.setStrokeColor(MUTED)
        self.canv.setLineWidth(0.8)
        self.canv.rect(0, -1, self.size, self.size, stroke=1, fill=0)


def CHECK(items):
    """A checklist: one empty box per line."""
    t = Table([[_Tick(), Paragraph(it, cell)] for it in items], colWidths=[7 * mm, W - 7 * mm])
    t.setStyle(TableStyle([
        ("VALIGN", (0, 0), (-1, -1), "TOP"), ("LEFTPADDING", (0, 0), (-1, -1), 2), ("RIGHTPADDING", (0, 0), (-1, -1), 4),
        ("TOPPADDING", (0, 0), (-1, -1), 3), ("BOTTOMPADDING", (0, 0), (-1, -1), 3), ("LINEBELOW", (0, 0), (-1, -2), 0.3, LINE),
    ]))
    story.append(t)
    SP(8)


def FLOW(steps, per_row=4):
    """A left-to-right chain of boxes with arrows: steps = [(title, small text), ...]."""
    box = ParagraphStyle("fb", parent=cell, fontSize=8.3, leading=10.4, alignment=1)
    arrow = ParagraphStyle("fa", parent=cell, fontName="UIB", fontSize=13, leading=14, alignment=1, textColor=ACC)
    aw = 6 * mm
    for start in range(0, len(steps), per_row):
        chunk = steps[start:start + per_row]
        bw = (W - aw * (per_row - 1)) / per_row
        cells, widths, styles = [], [], []
        for i, (t_, s_) in enumerate(chunk):
            col = len(cells)
            cells.append(Paragraph(f"<b>{t_}</b><br/><font size='7.4' color='#5b6773'>{s_}</font>", box))
            widths.append(bw)
            styles += [("BACKGROUND", (col, 0), (col, 0), CLICKBG), ("BOX", (col, 0), (col, 0), 0.6, ACC)]
            if i < len(chunk) - 1:
                cells.append(Paragraph("→", arrow))
                widths.append(aw)
        t = Table([cells], colWidths=widths)
        t.setStyle(TableStyle(styles + [("VALIGN", (0, 0), (-1, -1), "MIDDLE"), ("TOPPADDING", (0, 0), (-1, -1), 5),
                                        ("BOTTOMPADDING", (0, 0), (-1, -1), 6), ("LEFTPADDING", (0, 0), (-1, -1), 3), ("RIGHTPADDING", (0, 0), (-1, -1), 3)]))
        t.hAlign = "LEFT"
        story.append(t)
        SP(5)
    SP(4)


def c(t):
    """Inline code."""
    return f"<font name='Mono' size='8.3'>{escape(t)}</font>"


def link(url, text=None):
    return f"<a href='{url}' color='#0b5cad'><u>{escape(text or url)}</u></a>"


def CONTENTS(heading="Contents"):
    """The contents page, filled in from the H1 and H2 headings when the document is built."""
    story.append(Paragraph(heading, ParagraphStyle("toch", parent=h1)))
    toc = TableOfContents()
    toc.levelStyles = [
        ParagraphStyle("toc1", parent=body, fontName="UIB", fontSize=10.3, leading=15, spaceBefore=5, spaceAfter=0),
        ParagraphStyle("toc2", parent=body, fontSize=9.2, leading=12.6, leftIndent=12, spaceAfter=0, textColor=MUTED),
    ]
    toc.dotsMinLevel = 0
    story.append(toc)


class _Doc(BaseDocTemplate):
    def beforeDocument(self):
        # The document is laid out several times until the contents page settles: the bookmark names must repeat.
        _keys[0] = 0

    def afterFlowable(self, flowable):
        if isinstance(flowable, Paragraph) and flowable.style.name in ("h1", "h2"):
            level = 0 if flowable.style.name == "h1" else 1
            text = flowable.getPlainText()
            _keys[0] += 1
            key = f"h{_keys[0]}"
            self.canv.bookmarkPage(key)
            self.canv.addOutlineEntry(text, key, level=level, closed=level == 0)
            self.notify("TOCEntry", (level, text, self.page, key))


def build(out, doc_title, footer, author="", subject=""):
    def on_page(cv, doc):
        cv.saveState()
        if doc.page > 1:
            cv.setFont("UI", 7.5)
            cv.setFillColor(MUTED)
            cv.drawString(MARGIN, 10 * mm, footer)
            cv.drawRightString(A4[0] - MARGIN, 10 * mm, str(doc.page))
            cv.setStrokeColor(LINE)
            cv.setLineWidth(0.4)
            cv.line(MARGIN, 13 * mm, A4[0] - MARGIN, 13 * mm)
        cv.restoreState()

    doc = _Doc(out, pagesize=A4, leftMargin=MARGIN, rightMargin=MARGIN, topMargin=16 * mm, bottomMargin=18 * mm,
               title=doc_title, author=author, subject=subject)
    frame = Frame(doc.leftMargin, doc.bottomMargin, doc.width, doc.height, id="f",
                  leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0)
    doc.addPageTemplates([PageTemplate(id="p", frames=[frame], onPage=on_page)])
    doc.multiBuild(story)
    print("written", out, "pages", doc.page)
