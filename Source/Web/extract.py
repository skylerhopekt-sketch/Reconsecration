"""Recover this edition's embedded sources and data from the standalone HTML file."""
from pathlib import Path
import sys, json, re, base64
root=Path(__file__).resolve().parent
browser=root/'browser'
game=root/'game'
assets=game/'assets'
plates=browser/'plates'
audio=game/'audio'
html_path=Path(sys.argv[1])
html=html_path.read_text(encoding='utf-8')
# The repository may retain the earlier standalone file as an asset archive.
# Keep its media and use the current labels before recovering the source tree.
if '<title>Reconsecration</title>' not in html:
    sys.path.insert(0,str(root.parents[1]/'Distribution'))
    from refresh_browser import refresh_browser
    html=refresh_browser(html.encode('utf-8')).decode('utf-8')
def write(path,data):
    path.parent.mkdir(exist_ok=True,parents=True)
    path.write_bytes(data.encode('utf-8') if isinstance(data,str) else data)
def image(path,uri):
    assert uri.startswith('data:') and ';base64,' in uri
    write(path,base64.b64decode(uri.split(';base64,',1)[1],validate=True))
def output_json(path,object):
    write(path,json.dumps(object,ensure_ascii=False,indent=2)+'\n')
def getpart(tag,left,right):
    global html
    start=html.index(left)+len(left)
    end=html.index(right,start)
    value=html[start:end]
    html=html[:start]+'%%'+tag+'%%'+html[end:]
    return value
def key(k):
    assert re.fullmatch(r'[a-z0-9_]+',k)
    return k
license=getpart('LICENSE','<!-- ',' -->')
font=getpart('FONT',"@font-face{font-family:TempleDisplay;src:url('","') format('truetype')")
theme=getpart('THEME',"font-display:swap}\n","\n</style>")
config=json.loads(getpart('CONFIG','const CONFIG=',';\nconst SOUNDS='))
sounds=json.loads(getpart('SOUND','const SOUNDS=',';\n// The original game'))
engine=getpart('ENGINE','const SOUNDS=%%SOUND%%;\n','\n"use strict";')
ui=getpart('UI','%%ENGINE%%\n','\n</script>')
write(assets/'font-license.txt',license)
image(assets/'display.ttf',font)
write(browser/'theme.css',theme)
write(browser/'play.js',ui)
write(browser/'progress.js',engine)
write(browser/'view.html',html)
for k,uri in sounds.items():
    image(audio/(key(k)+'.mp3'),uri)
image(root/'plan'/'Temple-Plan.png',config.pop('plan'))
for k,uri in config.pop('details').items():
    image(root/'stills'/(key(k)+'.jpg'),uri)
boxes={}
for room in config['rooms']:
    k=key(room['id'])
    image(game/'views'/(k+'.jpg'),room.pop('image'))
    image(plates/(k+'_loose.png'),room.pop('loose'))
    boxes[k]=[]
    for index,(bounds,uri) in enumerate(room.pop('piles')):
        boxes[k].append(bounds)
        image(plates/(k+str(index)+'.png'),uri)
curios={}
finds=config.pop('finds')
for item in finds:
    k=key(item['id'])
    image(assets/'finds'/(k+'.png'),item.pop('art'))
    if 'prop' in item:
        bounds,uri=item.pop('prop')
        curios[k]=bounds
        image(plates/(k+'_prop.png'),uri)
output_json(plates/'boxes.json',boxes)
output_json(plates/'curios.json',curios)
output_json(assets/'finds.json',finds)
output_json(assets/'temple.json',config)
print(f'{len(boxes)} views, {len(finds)} finds, {len(sounds)} sounds extracted.')
