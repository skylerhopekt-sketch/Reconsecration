"""Assemble a portable offline edition from the same game assets as Godot."""
import argparse, base64, json, subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
GAME = HERE.parent / "game"
parser = argparse.ArgumentParser()
parser.add_argument("--draft", action="store_true", help="Allow absent art and use a temporary finds catalogue while modelling.")
parser.add_argument("--output", type=Path, default=HERE / "Reconsecration.html")
args = parser.parse_args()

def uri(kind, data):
    return 'data:' + kind + ';base64,' + base64.b64encode(data).decode('ascii')

def picture(path):
    if args.draft and not path.is_file():
        view = HERE.parent / "check" / (path.stem+".png")
        return uri("image/png",view.read_bytes()) if view.is_file() else ""
    return uri('image/jpeg' if path.suffix=='.jpg' else 'image/png', path.read_bytes())

def audio(name):
    # The recovered browser edition already includes the encoded tracks.
    # Use these bytes when present to preserve the standalone file exactly.
    encoded = GAME / 'audio' / (name+'.mp3')
    if encoded.is_file():
        return uri('audio/mpeg', encoded.read_bytes())
    src = GAME / 'audio' / (name+'.wav')
    return uri('audio/mpeg', subprocess.check_output(['ffmpeg', '-v','error','-i',str(src),'-c:a','libmp3lame','-b:a','112k' if name in ('room','yard') else '80k','-f','mp3','pipe:1']))

def dumps(data):
    return json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('</','<\\/')

data=json.loads((GAME / "assets/temple.json").read_text())
catalogue=GAME / "assets/finds.json"
if args.draft and not catalogue.is_file():
    # Temporary test records only. A production build always reads the catalogue.
    data["finds"]=[dict(id=f"draft{i}",name=f"Study {i+1}",gold=20+i,
        pile=i*4 if i<24 else 95,note="Artwork in preparation.") for i in range(25)]
else:
    data["finds"]=json.loads(catalogue.read_text())
items=data["finds"]
if not isinstance(items,list) or len(items)!=25:
    raise ValueError("The journal needs exactly 25 finds.")
details=HERE / "plates/curios.json"
curios=json.loads(details.read_text()) if details.is_file() else {}
ids=set()
locations=set()
for item in items:
    key=item["id"]
    pile=item["pile"]
    if not isinstance(key,str) or not key or Path(key).name!=key or key in ids:
        raise ValueError(f"Invalid or duplicate find ID {key!r}")
    if type(pile) is not int or not 0<=pile<6*len(data["rooms"]) or pile in locations:
        raise ValueError(f"Invalid or duplicate find location {pile!r}")
    if type(item["gold"]) is not int or item["gold"]<=0 or not all(isinstance(item[k],str) and item[k].strip() for k in ("name","note")):
        raise ValueError(f"Missing journal information for {key}")
    ids.add(key)
    locations.add(pile)
    art=GAME / "assets/finds" / (key+".png")
    item["art"]=picture(art)
    if key in curios:
        box=curios[key]
        if not isinstance(box,list) or len(box)!=4 or not all(type(v) in (float,int) and 0<=v<=1 for v in box) or min(box[2:])<=0:
            raise ValueError(f"Invalid prop bounds for {key}")
        prop=picture(HERE / "plates" / (key+"_prop.png"))
        if prop:
            item["prop"]=[box,prop]
    if not args.draft:
        with art.open("rb") as handle:
            header=handle.read(26)
        if header[:8]!=b"\x89PNG\r\n\x1a\n" or header[16:20]!=header[20:24]:
            raise ValueError(f"Expected square PNG artwork for {key}")
data["plan"]=picture(HERE.parent / "plan" / "Temple-Plan.png")
data["details"]={name:picture(HERE.parent / "stills" / (name+".jpg")) for name in ("camp","circle","nest")}
boxes=HERE / "plates/boxes.json"
bounds=json.loads(boxes.read_text()) if boxes.exists() or not args.draft else {}
for room in data["rooms"]:
    key=room["id"]
    room["image"]=picture(GAME / "views" / (key+".jpg"))
    room["loose"]=picture(HERE / "plates" / (key+"_loose.png"))
    room["piles"]=[]
    if args.draft and key not in bounds:
        bounds[key]=[[.31,.69,.12,.15],[.54,.66,.11,.12],[.39,.57,.085,.115],[.52,.58,.08,.08],[.42,.54,.06,.063],[.52,.53,.05,.055]]
    assert len(bounds[key]) == 6
    for i,box in enumerate(bounds[key]):
        assert len(box)==4 and min(box[2:])>0, (key, i, box)
        room["piles"].append([box, picture(HERE / "plates" / (key+str(i)+".png"))])
clips=['room','sell','door','scrub1','scrub2','scrub3','ignite','bell','creak']
outside=['yard','gravel1','gravel2','gravel3']
if not args.draft or all(any((GAME / 'audio' / (n+ext)).is_file() for ext in ('.mp3','.wav')) for n in outside):
    clips.extend(outside)
sounds={n:audio(n) for n in clips}
license=(GAME / "assets/font-license.txt").read_text().replace('--','—')
template=(HERE / "view.html").read_text()
for key,content in [
    ("THEME", (HERE / 'theme.css').read_text()),
    ("UI", (HERE / 'play.js').read_text()),
    ("ENGINE", (HERE / 'progress.js').read_text()),
    ("LICENSE", license),
    ("FONT", uri("font/ttf",(GAME / "assets/display.ttf").read_bytes())),
    ("CONFIG", dumps(data)),("SOUND", dumps(sounds))
]:
    tag="%%"+key+"%%"
    assert template.count(tag)==1
    template=template.replace(tag,content)
args.output.write_text(template)
print(args.output, args.output.stat().st_size)
