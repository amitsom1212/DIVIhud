"""Render 8 seconds using the Lua from the release archives and the mock MDL3 canvas."""
import argparse
import base64
import io
import json
import subprocess
import struct
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFont
from lupa.lua51 import LuaRuntime
from build import ROOT, OUTPUT, WORK, MOD, PATCH, GPU, gui_assets, read_zip, records
from verify import verify_archive
from generate_assets import FONT

CJK = Path('C:/Windows/Fonts/msyh.ttc')
FPS = 30
W, H = 540, 340


def simulator(source, mode, names):
    lua = LuaRuntime(unpack_returned_tuples=True)
    assert lua.eval('_VERSION') == 'Lua 5.1'
    prefix = (ROOT/'verify_hud.lua').read_text(encoding='utf-8-sig').split('local persisted')[0]
    body = source.rstrip().removesuffix('return M') + 'return {cfg=CFG,renderer=M3}'
    return lua.execute(prefix+'\nlocal hud=load_hud()\nlocal simulate=(function(...)\n'+
        (ROOT/'replay.lua').read_text(encoding='utf-8')+'\nend)(hud,created,select(3,...))\nreturn simulate',
        lambda: lua.execute(body),names.__contains__,mode)


def original():
    archive=read_zip(ROOT/'base'/'DivisionHUD-2.3.0.zip')
    key=gui_assets.LUA_TYPE,gui_assets.resource_hash(MOD)
    res=dict(records(archive[PATCH],archive[GPU]))
    old={}
    for name in ('mist_glass','mist_panel'):
        path=MOD+'/img/'+name
        _,dds,pixels=res[gui_assets.TEXTURE_TYPE,gui_assets.resource_hash(path+'/tex')]
        h,w=struct.unpack_from('<II',dds,204)
        old[path]=w,h,pixels[:w*h*4]
    return res[key][1][8:].decode(),old


@lru_cache(256)
def font(size, chinese=True):
    return ImageFont.truetype(str(CJK if chinese else FONT),size)


def rasterizer(images):
    @lru_cache(768)
    def icon(name,w,h,rgba):
        iw,ih,data=images[name]
        art=Image.frombytes('RGBA',(iw,ih),data).resize((w,h),Image.Resampling.LANCZOS)
        return ImageChops.multiply(art,Image.new('RGBA',art.size,rgba))

    def frame(layers):
        surface=Image.new('RGBA',(W,H))
        # Draw the actual reference coordinates at twice the 1080p size.
        for layer in layers.values():
            for d in layer.values():
                c=d['color']
                if not c: continue
                color=tuple(int(c[i]) for i in range(1,4))+(int(255 if c[4] is None else c[4]),)
                if not color[3]: continue
                x,y=round((d['x']-1081)*2),round((d['y']-489)*2)
                w,h=max(1,round((d['w'] or 0)*2)),max(1,round((d['h'] or 0)*2))
                k,o=d['kind'],d['opts']
                if k=='image' and d['name'].endswith('/mist_edge'):
                    continue  # drawn separately over the full viewport
                if k=='image':
                    surface.alpha_composite(icon(d['name'],w,h,color),(x,y))
                elif k=='line':
                    a,b=round((o[1]-1081)*2),round((o[2]-489)*2)
                    dx,dy=min(a,x)-3,min(b,y)-3
                    strip=Image.new('RGBA',(abs(a-x)+7,abs(b-y)+7))
                    ImageDraw.Draw(strip).line((x-dx,y-dy,a-dx,b-dy),fill=color,width=max(1,round(o[3]*2)))
                    surface.alpha_composite(strip,(dx,dy))
                elif k in ('rect','frame'):
                    strip=Image.new('RGBA',(w,h),color if k=='rect' else (0,0,0,0))
                    if k=='frame':
                        ImageDraw.Draw(strip).rectangle((0,0,w-1,h-1),outline=color,width=max(1,round(o*2)))
                    surface.alpha_composite(strip,(x,y))
                elif k=='text':
                    strip=Image.new('RGBA',(W,80))
                    ImageDraw.Draw(strip).text((0,0),d['name'],font=font(round(2*o['size'])),fill=color,anchor='lt')
                    surface.alpha_composite(strip,(x,y))
                else:
                    raise ValueError(k)
        return surface
    return frame


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    src,names,images=verify_archive(OUTPUT)
    for hz in (30,60,120):
        sim=simulator(src,2,names)
        for tick in range(8*hz):
            _,glitch,join,band=sim(tick/hz)
            if tick==2*hz: assert glitch>0
            if tick==2*hz: assert band==1
            if tick==3*hz: assert band==2 and glitch==1
            if tick==6*hz: assert band==0
            if tick==round(6.2*hz): assert abs(join-6.2)<0.0001
        print('Timeline passed at',hz,'fps')
    if args.check: return
    oldsrc,glass=original()
    raster=rasterizer({**images,**glass})
    sims=[simulator(oldsrc,1,names|set(glass)),simulator(src,2,names),simulator(src,3,names)]
    table,frames={},[]
    movie=WORK/'DivisionHUD-2.4.1.mp4'
    ew,eh,raw=images[MOD+'/img/mist_edge']
    alpha=Image.frombytes('RGBA',(ew,eh),raw).getchannel('A')
    rimbuf=io.BytesIO()
    alpha.save(rimbuf,format='PNG')
    rimdata=base64.b64encode(rimbuf.getvalue()).decode()
    edge=alpha.resize((640,360),Image.Resampling.BILINEAR)
    def colour(layers):
        for d in layers[1].values():
            if d['kind']=='image' and d['name'].endswith('/mist_edge'):
                c=d['color']
                return [int(c[i]) for i in range(1,5)]
        return [0,0,0,0]
    def stage(pic,c):
        scene=Image.new('RGB',(640,360),'#545f64')
        draw=ImageDraw.Draw(scene)
        draw.polygon([(0,330),(290,0),(461,0),(151,360),(0,360)],fill='#667277')
        if c[3]:
            scene.paste(tuple(c[:3]),(0,0,640,360),edge.point(lambda a: round(a*c[3]/255)))
        scene.paste(pic,(50,10),pic)
        return scene
    proc=subprocess.Popen(['ffmpeg','-hide_banner','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24',
        '-s','1440x810','-r',str(FPS),'-i','-','-c:v','libx264','-crf','14','-pix_fmt','yuv420p','-movflags','+faststart',str(movie)],stdin=subprocess.PIPE)
    for tick in range(8*FPS):
        t=tick/FPS
        layers=[sim(t)[0] for sim in sims]
        pics=[raster(l) for l in layers]
        edges=[colour(l) for l in layers]
        row=[]
        for pic in pics:
            buf=io.BytesIO()
            pic.save(buf,format='WEBP',lossless=True,method=0)
            data=base64.b64encode(buf.getvalue()).decode()
            row.append(table.setdefault(data,len(table)))
        frames.append(row+edges)
        canvas=Image.new('RGB',(1440,810),(20,24,27))
        draw=ImageDraw.Draw(canvas)
        draw.text((64,48),'DIVISION HUD    /    2.4.1',fill='#ff9826',font=font(33,False))
        draw.text((1376,54),'%05.2f  /  08.00'%t,fill='#c4cfd3',font=font(25,False),anchor='rt')
        for i in range(2):
            x=64+672*i
            draw.text((x,150),['2.3.0    旧版','2.4.1    全息终端'][i],font=font(23),fill='#f4f5f5')
            draw.rectangle((x,197,x+639,198),fill=['#85919b','#ff9225'][i])
            canvas.paste(stage(pics[i],edges[i]),(x,200))
        _,hp,note=next(row for row in [
            (7.5,'100%','复活 · 终端重新上线'),(7,'0%','死亡 · 所有画布清空'),
            (6.2,'86%','第四格就绪 · 底边闭合'),(5.8,'86%','脱险 · 周边警示淡出'),
            (5.1,'21%','再次受伤 · 信号干扰加重'),(4.3,'48%','恢复 · 从红色退回琥珀色'),
            (3,'30%','濒危 · 短促错行与红色脉冲'),(2,'60%','低血 · 地标提示退场，治疗针高亮'),
            (1,'100%','第三格呼叫 · 预估时间优先'),(0,'100%','接近移动雷达 · 扫描展开与余时线')] if t>=row[0])
        draw.text((64,613),hp,fill='#ffab55',font=font(45,False))
        draw.text((232,619),note,fill='#eff1ef',font=font(27))
        draw.text((66,694),'离线模拟   /   腰侧放大 2 倍，屏幕边缘按每个视口等比展示',fill='#a7bbc3',font=font(19))
        draw.rectangle((64,751,1376,753),fill='#434c51')
        draw.rectangle((64,751,64+1312*t/8,753),fill='#ff8b10')
        proc.stdin.write(canvas.tobytes())
        if tick in (10,14,24,61,92,130,142,190,215):
            canvas.save(WORK/('shot_%03d.png'%tick))
    proc.stdin.close()
    assert proc.wait()==0
    html=(ROOT/'replay.html').read_text(encoding='utf-8')
    (WORK/'replay.html').write_text(html.replace('/*DATA*/',json.dumps([list(table),frames,rimdata])),encoding='utf-8')
    print('Saved 240 frames x 3 variants with',len(table),'unique images')


if __name__=='__main__':
    main()
