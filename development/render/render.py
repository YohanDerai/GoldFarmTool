"""Transforme la sortie de scene.lua en image PNG.  python render.py entree.json sortie.png [zoom] [dossier d'icones]"""
import json,sys,os,math,re,hashlib
import numpy as np
from PIL import Image,ImageDraw,ImageFont
HERE=os.path.dirname(os.path.abspath(__file__)); ADDON=os.path.join(HERE,"..","..","GoldFarmTool")
D=json.load(open(sys.argv[1],encoding="utf-8")); Z=float(sys.argv[3]) if len(sys.argv)>3 else 2; ICONS=sys.argv[4] if len(sys.argv)>4 else None
N={n["id"]:n for n in D["nodes"]}; UI=D["ui"]
for n in N.values():
    n["kids"]=[]
    if n.get("text") is not None: n["text"]=str(n["text"])
for n in N.values():
    if n["parent"]: N[n["parent"]]["kids"].append(n["id"])
SW,SH=1900,1300
_rect={}
FX={"LEFT":0,"RIGHT":1};FY={"TOP":0,"BOTTOM":1}
def at(r,p):
    x=.5;y=.5
    for k,v in FX.items():
        if k in p:x=v
    for k,v in FY.items():
        if k in p:y=v
    return r[0]+(r[2]-r[0])*x,r[1]+(r[3]-r[1])*y,x,y
def fontof(n):
    f=N.get(n.get("fontId")); 
    if n.get("size"): f=n
    file=(f or {}).get("file","") ; size=(f or {}).get("size",12)
    path=os.path.join(ADDON,"Fonts",re.split(r"[\\/]",file)[-1]) if "Outfit" in file else "C:/Windows/Fonts/ARIALN.TTF"
    return path,size
_fc={}
def font(path,px):
    k=(path,round(px,1))
    if k not in _fc:_fc[k]=ImageFont.truetype(path,k[1])
    return _fc[k]
def plain(t): return re.sub(r"\|c[0-9a-fA-F]{8}|\|r","",t or "")
def textsize(n):
    p,s=fontof(n);f=font(p,s*Z);L=plain(n.get("text")).split("\n")
    return max(f.getlength(l) for l in L)/Z,len(L)*s*1.2
def rect(i):
    if i==UI: return (0,0,SW,SH)
    if i in _rect: return _rect[i]
    n=N[i]; _rect[i]=(0,0,0,0)
    if "all" in n and not n.get("points"): r=rect(n["all"]); _rect[i]=r; return r
    w,h=n.get("width"),n.get("height")
    if n["kind"]=="FontString":
        tw,th=textsize(n); w=w or tw; h=h or th
    par=rect(n["parent"]) if n["parent"] else (0,0,SW,SH)
    xs={};ys={}
    for a in n.get("points",[]):
        p=a[0];rel=par;rp=p;off=[]
        rest=a[1:]
        if rest and isinstance(rest[0],dict): rel=rect(rest[0]["ref"]);rest=rest[1:]
        elif rest and rest[0] is None: rest=rest[1:]
        if rest and isinstance(rest[0],str): rp=rest[0];rest=rest[1:]
        ox,oy=(rest+[0,0])[:2]; X,Y,_,_=at(rel,rp); _,_,fx,fy=at((0,0,1,1),p); xs[fx]=X+ox; ys[fy]=Y-oy
    def solve(m,sz):
        if 0 in m and 1 in m: return m[0],m[1]
        sz=sz or 0
        if 0 in m: return m[0],m[0]+sz
        if 1 in m: return m[1]-sz,m[1]
        if .5 in m: return m[.5]-sz/2,m[.5]+sz/2
        return 0,sz
    x=solve(xs,w);y=solve(ys,h)
    _rect[i]=(x[0],y[0],x[1],y[1]); return _rect[i]
for n in N.values():
    if n.get("child"): 
        r=rect(n["id"]); c=N[n["child"]]; _rect[n["child"]]=(r[0],r[1]-0,r[0]+(c.get("width") or 0),r[1]+(c.get("height") or 0))
box=None
for r in D["roots"]:
    q=rect(r); box=q if not box else (min(box[0],q[0]),min(box[1],q[1]),max(box[2],q[2]),max(box[3],q[3]))
M=22; ox,oy=box[0]-M,box[1]-M-(30 if any(True for _ in[0]) else 0); W=int((box[2]-ox+M)*Z);H=int((box[3]-oy+M)*Z)
bg=D["bg"]; canvas=np.zeros((H,W,3),np.float32); canvas[:]=np.array(bg[:3],np.float32)
_img={}
def load(tex):
    if tex in _img:return _img[tex]
    im=None
    if isinstance(tex,str):
        base=re.split(r"[\\/]",tex)[-1]
        p=os.path.join(ADDON,"Media",base)
        if "Media" in tex and os.path.exists(p): im=Image.open(p).convert("RGBA")
        elif ICONS and os.path.exists(os.path.join(ICONS,base.lower().replace(".blp","")+".png")): im=Image.open(os.path.join(ICONS,base.lower()+".png")).convert("RGBA")
        elif ICONS and os.path.exists(os.path.join(ICONS,base.lower()+".jpg")): im=Image.open(os.path.join(ICONS,base.lower()+".jpg")).convert("RGBA")
        elif "AlphaMask" in tex:
            im=Image.new("L",(256,256),0); ImageDraw.Draw(im).ellipse([2,2,253,253],fill=255); w=Image.new("L",im.size,255); im=Image.merge("RGBA",(w,w,w,im))
        elif "UI-Panel-Button" in tex:
            im=Image.new("RGBA",(80,22),(120,14,8,255)); d=ImageDraw.Draw(im); d.rectangle([0,0,79,21],outline=(70,60,50,255)); d.rectangle([2,2,77,10],fill=(150,22,12,255)); im=im
        elif "Rock" in tex:
            rs=np.random.RandomState(1); a=rs.normal(118,13,(64,64)); g=Image.fromarray(np.clip(a,0,255).astype(np.uint8)).resize((256,256),Image.BICUBIC); w=Image.new("L",g.size,255); im=Image.merge("RGBA",(g,g,g,w))
        elif "ExpandArrow" in tex:
            im=Image.new("RGBA",(64,64),(0,0,0,0)); ImageDraw.Draw(im).polygon([(20,10),(48,32),(20,54)],fill=(255,205,90,255))
        elif "OptionsButton" in tex:
            im=Image.new("RGBA",(64,64),(0,0,0,0)); d=ImageDraw.Draw(im)
            for k in range(8): a=k*math.pi/4; d.line([(32+16*math.cos(a),32+16*math.sin(a)),(32+27*math.cos(a),32+27*math.sin(a))],fill=(200,200,205,255),width=8)
            d.ellipse([14,14,50,50],fill=(200,200,205,255)); d.ellipse([25,25,39,39],fill=(60,60,70,255))
        elif "Icons" in tex or "INV" in tex:
            c=[90+b%110 for b in hashlib.md5(tex.encode()).digest()[:3]]; im=Image.new("RGBA",(64,64),(*c,255)); d=ImageDraw.Draw(im); d.polygon([(0,64),(64,0),(64,64)],fill=tuple(int(v*.6) for v in c)+(255,))
        elif "SizeGrabber" in tex or "Searchbox" in tex: im=None
        else: im=None
    _img[tex]=im; return im
def slc(im,m,w,h):
    l,t,r,b=[int(v) for v in m]; L,T,R,B=[int(round(v*Z)) for v in(l,t,r,b)]; L=min(L,w//2);R=min(R,w-L);T=min(T,h//2);B=min(B,h-T); iw,ih=im.size
    out=Image.new("RGBA",(w,h)); X=[(0,l,0,L),(l,iw-r,L,w-R),(iw-r,iw,w-R,w)];Y=[(0,t,0,T),(t,ih-b,T,h-B),(ih-b,ih,h-B,h)]
    for a,b1,c,d in X:
        for e,f,g,k in Y:
            if d>c and k>g and b1>a and f>e: out.paste(im.crop((a,e,b1,f)).resize((d-c,k-g),Image.BICUBIC),(c,g))
    return out
def px(r): return [int(round((r[0]-ox)*Z)),int(round((r[1]-oy)*Z)),int(round((r[2]-ox)*Z)),int(round((r[3]-oy)*Z))]
def picture(n,w,h):
    tex=n.get("texture"); 
    if tex is None:
        c=n.get("color")
        if c is None: return None
        a=np.ones((h,w,4),np.float32); a[:]=np.array([c[0],c[1],c[2],1 if c[3] is None else c[3]] if len(c)>3 else [*c[:3],1],np.float32)
    else:
        im=load(tex)
        if im is None: return None
        if n.get("slice") and any(n["slice"]): im=slc(im,n["slice"],w,h)
        else:
            co=n.get("coord")
            if co and len(co)>=4 and "Buttons" not in str(tex): im=im.crop((int(co[0]*im.width),int(co[2]*im.height),max(int(co[0]*im.width)+1,int(co[1]*im.width)),max(int(co[2]*im.height)+1,int(co[3]*im.height))))
            if n.get("rot"): im=im.rotate(math.degrees(n["rot"]),Image.BICUBIC)
            if "Rock" in str(tex): t=Image.new("RGBA",(w,h)); [t.paste(im.resize((int(256*Z),)*2),(x,y)) for x in range(0,w,int(256*Z)) for y in range(0,h,int(256*Z))]; im=t
            else: im=im.resize((w,h),Image.LANCZOS if im.width>w else Image.BICUBIC)
        a=np.asarray(im,np.float32)/255
    a=a.copy(); g=n.get("grad")
    if g and not n.get("vertex_after"):
        lo,hi=np.array(g[1],np.float32),np.array(g[2],np.float32)
        if g[0]=="VERTICAL": t=np.linspace(1,0,h,dtype=np.float32)[:,None,None]
        else: t=np.linspace(0,1,w,dtype=np.float32)[None,:,None]
        a*=lo+(hi-lo)*t
    elif n.get("vertex"): v=n["vertex"]; a*=np.array([v[0],v[1],v[2],1 if len(v)<4 or v[3] is None else v[3]],np.float32)
    return a
def comp(a,x,y,clip):
    h,w=a.shape[:2]; x0,y0=max(x,clip[0],0),max(y,clip[1],0);x1,y1=min(x+w,clip[2],W),min(y+h,clip[3],H)
    if x1<=x0 or y1<=y0:return
    s=a[y0-y:y1-y,x0-x:x1-x]; al=s[...,3:4]; canvas[y0:y1,x0:x1]=canvas[y0:y1,x0:x1]*(1-al)+s[...,:3]*al
def maskof(ids,r,w,h):
    m=np.ones((h,w),np.float32)
    for i in ids:
        q=px(rect(i)); mw,mh=q[2]-q[0],q[3]-q[1]
        if mw<1 or mh<1: return m*0
        a=picture({**N[i],"vertex":None},mw,mh)
        if a is None: continue
        full=np.zeros((h,w),np.float32); X,Y=q[0]-r[0],q[1]-r[1]; x0,y0=max(X,0),max(Y,0);x1,y1=min(X+mw,w),min(Y+mh,h)
        if x1>x0 and y1>y0: full[y0:y1,x0:x1]=a[y0-Y:y1-Y,x0-X:x1-X,3]
        m*=full
    return m
def drawtext(n,al,clip):
    p,s=fontof(n);f=font(p,s*Z);r=rect(n["id"]);col=n.get("textColor") or [1,1,1]; size=s*Z
    lines=(n.get("text") or "").split("\n"); wrap=n.get("wrap"); w=r[2]-r[0]
    if wrap and n.get("width"):
        out=[]
        for l in lines:
            cur=""
            for wd in l.split(" "):
                if f.getlength(plain(cur+" "+wd))/Z>w and cur: out.append(cur);cur=wd
                else: cur=(cur+" "+wd) if cur else wd
            out.append(cur)
        lines=out
    y=(r[1]+r[3])/2-len(lines)*s*1.2/2 if not wrap else r[1]
    fixed=n.get("width") or len(n.get("points",[]))>1
    for l in lines:
        tw=f.getlength(plain(l))/Z
        if not wrap and fixed and tw>w+1:
            t=plain(l)
            while l and f.getlength(plain(l)+"...")/Z>w: l=re.sub(r"(\|r|\|c[0-9a-fA-F]{0,8}|.)$","",l)
            l+="..."; tw=f.getlength(plain(l))/Z
        j=n.get("justify","CENTER"); x=r[0] if j=="LEFT" else r[2]-tw if j=="RIGHT" else (r[0]+r[2]-tw)/2
        X=(x-ox)*Z; Y=(y-oy)*Z; c=col
        lay=Image.new("L",(int(tw*Z)+12,int(size*1.6)),0); parts=[]; cx=4.0
        for tok in re.split(r"(\|c[0-9a-fA-F]{8}|\|r)",l):
            if tok.startswith("|c"): c=[int(tok[k:k+2],16)/255 for k in(4,6,8)]
            elif tok=="|r": c=col
            elif tok: parts.append((cx,tok,c)); cx+=f.getlength(tok)
        for sh in(1,0):
            for px0,t,c in parts:
                im=Image.new("L",lay.size,0); ImageDraw.Draw(im).text((px0,size*.1),t,font=f,fill=255); a=np.asarray(im,np.float32)/255
                k=np.zeros((*a.shape,4),np.float32); k[...,3]=a*al*(N.get(n.get("fontId"),{}).get("shadow",.75) if n.get("shadow") is None else n["shadow"] if sh else 1)
                if not sh: k[...,:3]=c[:3]; k[...,3]=a*al
                comp(k,int(X-4+(Z if sh else 0)),int(Y+(Z if sh else 0)),clip)
        y+=s*1.2
LAY=["BACKGROUND","BORDER","ARTWORK","OVERLAY"]; STR=["BACKGROUND","LOW","MEDIUM","HIGH","DIALOG","FULLSCREEN","FULLSCREEN_DIALOG","TOOLTIP"]
todo=[]
def walk(i,al,clip,strata,level):
    n=N[i]
    if n["shown"] is False: return
    al*=n.get("alpha",1) if n.get("alpha") is not None else 1; strata=n.get("strata") or strata; level=n.get("level") or level
    todo.append((STR.index(strata),level,len(todo),i,al,clip))
    if n["kind"]=="ScrollFrame": q=px(rect(i)); clip=(max(clip[0],q[0]),max(clip[1],q[1]),min(clip[2],q[2]),min(clip[3],q[3]))
    for k in n["kids"]:
        if N[k]["kind"] not in("Texture","FontString","MaskTexture","Line","AnimationGroup","Animation"): walk(k,al,clip,strata,level+1)
for r in D["roots"]: walk(r,1,(0,0,W,H),"MEDIUM",1)
for _,_,_,i,al,clip in sorted(todo):
    n=N[i]
    if n["kind"]=="PlayerModel": continue
    if n.get("backdrop"):
        q=px(rect(i)); im=Image.new("RGBA",(q[2]-q[0],q[3]-q[1])); d=ImageDraw.Draw(im)
        for k,c in enumerate([(60,50,40),(150,135,110),(205,190,160),(150,130,100),(80,66,50)]): d.rounded_rectangle([int((3+k*1.1)*Z)]*2+[im.width-int((3+k*1.1)*Z),im.height-int((3+k*1.1)*Z)],int(6*Z),outline=(*c,255),width=int(1.2*Z))
        a=np.asarray(im,np.float32)/255; a=a.copy(); a[...,3]*=al; comp(a,q[0],q[1],clip)
    thumb=n.get("thumb")
    regs=[N[k] for k in n["kids"] if N[k]["kind"] in("Texture","FontString","Line") and N[k]["shown"] is not False and N[k].get("layer")!="HIGHLIGHT"]
    for m in sorted(regs,key=lambda m:(LAY.index(m.get("layer") or "ARTWORK"),m.get("sub") or 0,m["id"])):
        a1=al*(m.get("alpha",1) if m.get("alpha") is not None else 1)
        if m["id"]==thumb:
            R=rect(i); lo,hi=n.get("min",0),n.get("max",1); t=((n.get("value") or 0)-lo)/((hi-lo) or 1); w,h=m["width"],m["height"]
            x=R[0]+(R[2]-R[0]-w)*t if R[2]-R[0]>R[3]-R[1] else (R[0]+R[2]-w)/2; y=(R[1]+R[3]-h)/2 if R[2]-R[0]>R[3]-R[1] else R[1]+(R[3]-R[1]-h)*t; _rect[m["id"]]=(x,y,x+w,y+h)
        if m["kind"]=="FontString":
            if m.get("text"): drawtext(m,a1,clip)
            continue
        if m["kind"]=="Line":
            def pt(a): X,Y,_,_=at(rect(a[1]["ref"]),a[0]); return (X+a[2]-ox)*Z,(Y-a[3]-oy)*Z
            (x0,y0),(x1,y1)=pt(m["from"]),pt(m["to"]); X,Y=int(min(x0,x1))-6,int(min(y0,y1))-6; im=Image.new("L",((int(abs(x1-x0))+14)*3,(int(abs(y1-y0))+14)*3))
            ImageDraw.Draw(im).line([((x0-X)*3,(y0-Y)*3),((x1-X)*3,(y1-Y)*3)],fill=255,width=int(m["thick"]*Z*3)); im=im.resize((im.width//3,im.height//3),Image.LANCZOS)
            a=np.zeros((im.height,im.width,4),np.float32); a[...,:3]=m["color"][:3]; a[...,3]=np.asarray(im,np.float32)/255*a1; comp(a,X,Y,clip); continue
        q=px(rect(m["id"])); w,h=q[2]-q[0],q[3]-q[1]
        if w<1 or h<1 or w>9000 or h>9000: continue
        a=picture(m,w,h)
        if a is None: continue
        a[...,3]*=a1
        if m.get("masks"): a[...,3]*=maskof(m["masks"],q,w,h)
        comp(a,q[0],q[1],clip)
Image.fromarray(np.clip(canvas*255,0,255).astype(np.uint8)).save(sys.argv[2])
print(sys.argv[2],W,H)
