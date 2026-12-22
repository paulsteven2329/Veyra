"""Generate a readable LinkedIn system design graphic from the current architecture."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"docs/architecture"
OUT.mkdir(parents=True,exist_ok=True)
W,H=1440,1800
BG="#080C0B"; PANEL="#101A16"; EDGE="#284237"; GREEN="#10B981"; MINT="#A7F3D0"; WHITE="#F2F7F5"; MUTED="#A3B5AD"
FONT=ROOT/"assets/fonts/Inter.ttf"

def font(size,bold=False):
    f=ImageFont.truetype(str(FONT),size)
    if bold:
        try:f.set_variation_by_name("Bold")
        except OSError:pass
    return f

def render():
    im=Image.new("RGB",(W,H),BG); d=ImageDraw.Draw(im)
    def text(x,y,t,size=28,color=WHITE,bold=False,anchor=None):
        d.text((x,y),t,font=font(size,bold),fill=color,anchor=anchor)
    def box(x,y,w,h,fill=PANEL):
        d.rounded_rectangle((x,y,x+w,y+h),radius=22,fill=fill,outline=EDGE,width=2)
    def arrow(x,y1,y2,color=GREEN):
        d.line((x,y1,x,y2-12),fill=color,width=4)
        d.polygon([(x,y2),(x-9,y2-14),(x+9,y2-14)],fill=color)
    d.polygon([(62,51),(88,51),(112,103),(97,119)],fill="#047857")
    d.polygon([(97,119),(140,45),(165,45),(115,119)],fill=MINT)
    text(184,58,"VEYRA",42,bold=True)
    text(1375,67,"SYSTEM DESIGN  /  SOCIAL NETWORK",23,MUTED,anchor="ra")
    text(60,143,"How Veyra works",69,bold=True)
    text(62,229,"A lightweight social app built with Flutter + Supabase",31,MINT)
    box(60,301,1320,154)
    text(90,320,"1   FLUTTER APP",30,MINT,True)
    text(90,373,"Mobile and web",37,bold=True)
    text(1370,380,"Feed  ·  Explore  ·  Chats  ·  Connections",27,MUTED,anchor="ra")
    arrow(720,455,495)
    text(745,458,"Secure requests",23,MUTED)
    box(60,495,1320,365,"#12231B")
    text(90,515,"2   SUPABASE",33,MINT,True)
    text(1370,523,"MANAGED BACKEND",23,MUTED,anchor="ra")
    for x,y,label,description,tech in [
        (90,581,"Sign in","Account identity","Google OAuth / Auth"),
        (745,581,"Send and receive","Posts, messages, follows","PostgREST / RPC"),
        (90,714,"Live updates","New messages and reactions","Realtime"),
        (745,714,"Share images","Private media access","Storage / signed URLs")]:
        box(x,y,605,120)
        text(x+20,y+12,label,30,bold=True)
        text(x+20,y+52,description,25,MUTED)
        text(x+20,y+85,tech,22,MINT)
    arrow(720,860,904)
    text(745,868,"Read • write • authorize",23,MUTED)
    box(60,904,1320,158)
    text(90,921,"3   POSTGRESQL",30,MINT,True)
    text(90,968,"Stores posts, profiles, connections and messages",30,bold=True)
    text(90,1012,"Row-level security controls who can see and change each record.",25,MUTED)
    box(60,1080,1320,68)
    text(82,1095,"Mobile push (optional)",24,MINT,True)
    text(435,1095,"Message event  →  Edge Function  →  Firebase notifications",24)
    d.line((60,1184,1380,1184),fill=EDGE,width=2)
    text(60,1205,"CAPACITY PLANNING",25,MINT,True)
    text(60,1242,"What if 10,000 people use Veyra daily?",45,bold=True)
    text(60,1304,"Daily assumptions per user",25,MUTED)
    text(60,1340,"20 feed opens  ·  10 messages  ·  2 posts  ·  10 likes",28)
    def metric(x,y,w,number,label,formula):
        box(x,y,w,137)
        text(x+20,y+11,number,43,MINT,True)
        text(x+20,y+66,label,25,bold=True)
        text(x+20,y+101,formula,21,MUTED)
    metric(60,1390,420,"200K/day","Feed opens","10K × 20")
    metric(510,1390,420,"220K/day","User write actions","10K × (10 + 2 + 10)")
    metric(960,1390,420,"30 GB/mo","New images","20% of posts × 250 KB")
    box(60,1546,1320,121,"#12231B")
    text(82,1562,"185 reads/sec",40,MINT,True)
    text(82,1610,"Illustrative 10× peak feed load",25)
    text(620,1571,"200K opens × 8 queries = 1.6M reads/day",25,bold=True)
    text(620,1611,"1.6M ÷ 86,400 seconds × 10",24,MUTED)
    text(60,1692,"All figures are estimates for capacity planning. Media traffic, indexes, event fan-out",23,MUTED)
    text(60,1724,"and retries add load. See the detailed architecture for extended calculations.",23,MUTED)
    text(60,1763,"VEYRA  /  ENGINEERING PORTFOLIO",21,MINT,True)
    text(1380,1763,"ESTIMATE MODEL",21,MUTED,anchor="ra")
    return im

if __name__=="__main__":
    image=render()
    image.save(OUT/"veyra-architecture-linkedin.png",optimize=True)
    frames=[]
    for step in range(8):
        frame=image.copy();d=ImageDraw.Draw(frame)
        for top,bottom in [(455,495),(860,904)]:
            y=top+8+(bottom-top-17)*step/7
            d.ellipse((713,y-7,727,y+7),fill=MINT)
        frames.append(frame.resize((1200,1500),Image.Resampling.LANCZOS).quantize(colors=128))
    frames[0].save(OUT/"veyra-architecture-linkedin.gif",save_all=True,append_images=frames[1:],duration=160,loop=0,optimize=True)
