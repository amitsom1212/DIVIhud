"""Offline contact sheet using the packaged Lua and the existing mock canvas."""
from PIL import Image, ImageDraw
from lupa.lua51 import LuaRuntime
from replay import ROOT, WORK, OUTPUT, verify_archive, rasterizer, font

src,names,images=verify_archive(OUTPUT)
lua=LuaRuntime(unpack_returned_tuples=True)
prefix=(ROOT/'verify_hud.lua').read_text(encoding='utf8').split('local persisted')[0]
body=src.rstrip().removesuffix('return M')+'return {cfg=CFG,renderer=M3}'
sim=(ROOT/'replay.lua').read_text(encoding='utf8').replace('return function(t)','return function(t,name) point.name=name')
draw=lua.execute(prefix+'\nlocal hud=load_hud()\nreturn (function(...)\n'+sim+'\nend)(hud,created,2)',
                 lambda:lua.execute(body),names.__contains__)
render=rasterizer(images)
canvas=Image.new("RGB",(1232,644),"#151b1f")
pen=ImageDraw.Draw(canvas)
pen.text((44,26),"DIVISION HUD   /   2.4.1",font=font(30,False),fill="#ff9018")
pen.text((1188,29),"附近兴趣点    /    12 种表盘",font=font(24),fill="#e8eef0",anchor="rt")
labels=["激光雷达站","通信设施","地震探测仪","逃生舱","黑匣子上传","机器人前哨","聚变电池",
        "货运集装箱","备用撤离点","变异虫卵","凝视尖塔","潜伏虫巢"]
for i,label in enumerate(labels):
    layer=draw(0.85,label)[0][4]
    assert any(v["name"]==label for v in layer.values())
    art=render({4:layer})
    art=art.crop(art.getbbox())
    x,y=44+(i%3)*388,91+(i//3)*120
    pen.rectangle((x,y,x+367,y+104),fill="#434f55")
    canvas.paste(art,(x+(368-art.width)//2,y+(105-art.height)//2),art)
pen.text((44,586),"离线模拟    /    前四个为原有表盘，其余为新增类别。中文字体以游戏内显示为准。",font=font(19),fill="#a8b6bc")
canvas.save(WORK/'POI-2.4.1.png')
