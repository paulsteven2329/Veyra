"""Create GIFs from Flutter-rendered demo captures, with readable captions."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"docs/linkedin"
PREV=ROOT/"docs/previews/emerald"
SRC=OUT/"frames"
FONT=ROOT/"assets/fonts/Inter.ttf"
BG="#080C0B"; WHITE="#F2F7F5"; MINT="#A7F3D0"; EDGE="#30493D"; MUTE="#A3B5AD"

def font(size,bold=False):
    f=ImageFont.truetype(str(FONT),size)
    if bold:
        try:f.set_variation_by_name("Bold")
        except OSError:pass
    return f

def panel(title,sub,source,number,total,wide=False):
    screenshot=Image.open(source).convert("RGB")
    wide=screenshot.width>screenshot.height
    height=840 if wide else 1350
    canvas=Image.new("RGB",(1080,height),BG);d=ImageDraw.Draw(canvas)
    d.polygon([(45,34),(66,34),(86,77),(74,90)],fill="#047857")
    d.polygon([(74,90),(110,27),(132,27),(89,90)],fill=MINT)
    d.text((150,40),"VEYRA",font=font(40,True),fill=WHITE)
    d.text((1030,49),"FLUTTER UI  /  DEMO DATA",font=font(21),fill=MUTE,anchor="ra")
    d.text((54,121),title,font=font(50,True),fill=WHITE)
    d.text((56,186),sub,font=font(24),fill=MINT)
    if wide:
        w,h=930,round(930*screenshot.height/screenshot.width)
        y=238
    else:
        h=1030;w=round(h*screenshot.width/screenshot.height);y=236
    x=(1080-w)//2
    d.rounded_rectangle((x-12,y-12,x+w+12,y+h+12),radius=27,fill="#131C18",outline=EDGE,width=3)
    shot=screenshot.resize((w,h),Image.Resampling.LANCZOS)
    mask=Image.new("L",(w,h),0);ImageDraw.Draw(mask).rounded_rectangle((0,0,w,h),radius=20,fill=255)
    canvas.paste(shot,(x,y),mask)
    d.text((55,height-50),"EXPRESS. CONNECT. DISCOVER.",font=font(21,True),fill=MINT)
    for i in range(total):
        d.rounded_rectangle((890+i*35,height-45,915+i*35,height-38),radius=3,fill=MINT if i==number else EDGE)
    return canvas

def gif(name,slides):
    panels=[panel(*s,i,len(slides)) for i,s in enumerate(slides)]
    frames=[]; durations=[]
    for i,p in enumerate(panels):
        frames.append(p.quantize(colors=192));durations.append(2200)
        nxt=panels[(i+1)%len(panels)]
        for j in (1,2,3):
            frames.append(Image.blend(p,nxt,j/4).quantize(colors=192));durations.append(100)
    frames[0].save(OUT/name,save_all=True,append_images=frames[1:],duration=durations,loop=0,optimize=True)
    panels[0].save(OUT/(name.replace(".gif","-cover.png")),optimize=True)

gif("social-feed-demo.gif",[
    ("Discover & share","A feed for conversations and ideas",SRC/"social-feed.png"),
    ("Engage with posts","Like, reply, repost and bookmark",SRC/"social-liked.png"),
    ("Explore people","Search posts, hashtags and profiles",SRC/"social-explore.png"),
    ("Stay informed","In-app notifications",SRC/"social-notifications.png"),
])
gif("chat-and-connections.gif",[
    ("Conversations","Search, unread filters and pinned chats",PREV/"390-Dark-chats.png"),
    ("Private messaging","Emerald message bubbles and grouped replies",PREV/"390-Dark-conversation.png"),
    ("Your connections","A visual graph of accepted connections",PREV/"390-Dark-profile.png"),
    ("Light appearance","The same profile design in soft white",PREV/"390-Light-profile.png"),
])
gif("responsive-ui.gif",[
    ("Designed for larger screens","A two-pane desktop chat experience",PREV/"1366-Dark-conversation.png"),
    ("Connections at a glance","Profile and interactive connection tree",PREV/"1366-Light-profile.png"),
])
