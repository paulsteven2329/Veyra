"""Render the social architecture and illustrative capacity estimates for sharing."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "architecture"
OUT.mkdir(parents=True, exist_ok=True)
W, H = 1600, 2000
BG = "#080C0B"
PANEL = "#101915"
PANEL2 = "#15251E"
RULE = "#2B4036"
GREEN = "#10B981"
MINT = "#A7F3D0"
TEXT = "#F2F7F5"
MUTED = "#A3B5AD"
FONT = ROOT / "assets/fonts/Inter.ttf"

def font(size, bold=False):
    f = ImageFont.truetype(str(FONT), size)
    if bold:
        try:
            f.set_variation_by_name("Bold")
        except OSError:
            pass
    return f

def render():
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    def text(x, y, value, size=26, fill=TEXT, bold=False, anchor=None):
        d.text((x, y), value, font=font(size,bold), fill=fill, anchor=anchor)
    def box(x,y,w,h,fill=PANEL,outline=RULE,r=18):
        d.rounded_rectangle((x,y,x+w,y+h),radius=r,fill=fill,outline=outline,width=2)
    def line(points, fill=GREEN, width=3, arrow=True):
        d.line(points,fill=fill,width=width,joint="curve")
        if arrow:
            import math
            x,y=points[-1]; px,py=points[-2]
            a=math.atan2(y-py,x-px)
            d.polygon([(x,y),(x-13*math.cos(a-.5),y-13*math.sin(a-.5)),(x-13*math.cos(a+.5),y-13*math.sin(a+.5))],fill=fill)
    def small(x,y,label,sub,detail,w=325):
        box(x,y,w,145)
        d.rounded_rectangle((x+18,y+19,x+25,y+53),radius=3,fill=GREEN)
        text(x+37,y+18,label,27,bold=True)
        text(x+20,y+66,sub,23,fill=MINT)
        text(x+20,y+101,detail,21,fill=MUTED)
    # Brand
    d.polygon([(65,53),(91,53),(117,107),(100,122)], fill="#047857")
    d.polygon([(100,122),(144,46),(170,46),(119,122)],fill=MINT)
    text(188,54,"VEYRA",42,bold=True)
    text(1525,70,"SOCIAL NETWORK  /  SYSTEM DESIGN",21,fill=MUTED,anchor="ra")
    text(70,139,"Social architecture",69,bold=True)
    text(73,221,"Express. Connect. Discover.",29,fill=MINT)
    text(1525,229,"FLUTTER + SUPABASE",23,fill=MUTED,anchor="ra")
    d.line((72,282,1528,282),fill=RULE,width=2)

    text(72,303,"01",22,fill=GREEN,bold=True)
    text(125,303,"CLIENT APPLICATIONS",23,fill=MUTED,bold=True)
    box(72,349,1456,153,PANEL2)
    text(102,373,"Flutter",37,bold=True)
    text(102,424,"Android / iOS   •   Web",27,fill=MINT)
    d.line((566,373,566,477),fill=RULE,width=2)
    text(600,375,"Shared social screens",30,bold=True)
    text(600,419,"Feed · Explore · Chat · Profile",25,fill=MUTED)
    d.line((1124,373,1124,477),fill=RULE,width=2)
    text(1160,375,"Client state",30,bold=True)
    text(1160,419,"Riverpod / GoRouter",23,fill=MUTED)
    # Interface path
    line([(800,502),(800,535)],arrow=False)
    d.line((235,535,1365,535),fill=GREEN,width=3)
    for x in (235,610,985,1365):
        line([(x,535),(x,553)])
    text(823,503,"HTTPS + authenticated session",20,fill=MUTED,anchor="la")

    # Supabase interface nodes
    small(72,553,"Auth","Google OAuth","Session + JWT",w=326)
    small(447,553,"PostgREST / RPC","Social + chat API","Read / write / group RPC",w=326)
    small(822,553,"Realtime","DB subscriptions","Engagement + messages",w=326)
    small(1197,553,"Storage","Private image bucket","Signed media URLs",w=331)
    line([(610,698),(610,770)])
    line([(985,770),(985,698)],fill=MINT)
    line([(1365,698),(1365,770)],fill=MUTED)
    text(90,725,"02",22,fill=GREEN,bold=True)
    text(143,725,"SUPABASE DATA PLANE",23,fill=MUTED,bold=True)
    box(72,770,1456,221,PANEL2)
    text(102,792,"PostgreSQL",36,bold=True)
    text(1520,807,"RLS  •  foreign keys  •  cursor indexes",23,fill=MINT,anchor="ra")
    for x,heading,body1,body2 in [
        (102,"Social","Posts / likes / replies","Followers / bookmarks"),
        (596,"Communication","Connections / direct chat","Groups / memberships"),
        (1090,"Safety + activity","Blocks / mutes / reports","Notification records"),
    ]:
        text(x,860,heading,27,bold=True)
        text(x,906,body1,23,fill=MUTED)
        text(x,943,body2,23,fill=MUTED)
    d.line((565,857,565,961),fill=RULE,width=2)
    d.line((1060,857,1060,961),fill=RULE,width=2)

    # Optional push distinction
    box(72,1015,1456,84,fill=PANEL)
    text(98,1034,"OPTIONAL MOBILE PUSH",21,fill=MINT,bold=True)
    text(465,1031,"Direct message webhook",24)
    line([(760,1055),(817,1055)],fill=MUTED)
    text(839,1031,"Edge Function",24)
    line([(1019,1055),(1070,1055)],fill=MUTED)
    text(1091,1031,"Firebase Cloud Messaging",24)

    d.line((72,1131,1528,1131),fill=RULE,width=2)
    text(72,1150,"03",22,fill=GREEN,bold=True)
    text(125,1150,"NAPKIN MATH   /   ILLUSTRATIVE LOAD MODEL",23,fill=MUTED,bold=True)
    text(72,1193,"10,000 daily active users",46,bold=True)
    text(73,1254,"Assume 20 feed loads, 10 messages, 2 posts and 10 likes per user/day.",26,fill=MUTED)

    def metric(x,y,w,number,heading,formula,foot):
        box(x,y,w,191)
        text(x+22,y+19,heading,23,fill=MUTED,bold=True)
        text(x+22,y+56,number,44,bold=True,fill=MINT)
        text(x+22,y+121,formula,23)
        text(x+22,y+155,foot,20,fill=MUTED)
    metric(72,1300,710,"200K / day","FEED OPENS","10K × 20 = 200K loads","8 base queries/load → 1.6M reads/day")
    metric(818,1300,710,"220K / day","LOGICAL WRITES","10K × (10 + 2 + 10)","≈2.55/sec mean · ≈25.5/sec at 10×")
    metric(72,1507,710,"185 reads/sec","ESTIMATED PEAK","1.6M ÷ 86,400 × 10","Feed base queries only · no refresh amplification")
    metric(818,1507,710,"30 GB / month","NEW IMAGE STORAGE","20K posts × 20% × 250 KB × 30","1 GB/day · before retention or backups")
    box(72,1714,1456,132,PANEL2)
    text(97,1732,"RAW ROW STORAGE",22,fill=MUTED,bold=True)
    text(97,1769,"~4.8 GB / month",36,bold=True,fill=MINT)
    text(97,1812,"100K × 1 KB + 20K × 2 KB + 100K × 0.2 KB per day",21)
    d.line((830,1735,830,1825),fill=RULE,width=2)
    text(860,1732,"MEDIA TRANSFER SCENARIO",22,fill=MUTED,bold=True)
    text(860,1769,"~300 GB / day",36,bold=True,fill=MINT)
    text(860,1812,"200K loads × 6 images × 250 KB · uncached",21)

    text(72,1871,"Illustrative sizing assumptions. Decimal KB/GB, 30-day month, 10× peak factor.",22,fill=MUTED)
    text(72,1906,"Excludes indexes/WAL, realtime fan-out, presence, signed URL calls and retries. Plan quotas separately.",21,fill=MUTED)
    d.line((72,1944,1528,1944),fill=RULE,width=2)
    text(72,1960,"VEYRA  /  ARCHITECTURE PORTFOLIO",21,fill=MINT,bold=True)
    text(1528,1960,"ESTIMATE MODEL  ·  DEC 2026",21,fill=MUTED,anchor="ra")
    return im

if __name__ == "__main__":
    image = render()
    image.save(OUT / "veyra-architecture-detailed.png", optimize=True)
    # Subtle flow animation, with all labels static and readable.
    frames = []
    for step in range(8):
        frame = image.copy()
        draw = ImageDraw.Draw(frame)
        for x in (235, 610, 985, 1365):
            y = 535 + 15 * step / 7
            draw.ellipse((x-6,y-6,x+6,y+6),fill=MINT)
        frame = frame.resize((1200,1500),Image.Resampling.LANCZOS)
        frames.append(frame.quantize(colors=128,method=Image.Quantize.MEDIANCUT))
    frames[0].save(OUT / "veyra-architecture-detailed.gif",save_all=True,append_images=frames[1:],duration=180,loop=0,optimize=True)
    print(OUT / "veyra-architecture-detailed.png")
    print(OUT / "veyra-architecture-detailed.gif")
