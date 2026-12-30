"""Run after the release exports. Package an HTTP build and a local HTML edition."""
import argparse, base64, configparser, gzip, json, zipfile
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--web-only', action='store_true', help='Skip ZIP and offline HTML')
args = parser.parse_args()

build=Path('build')
presets=configparser.ConfigParser(interpolation=None)
presets.read('export_presets.cfg',encoding='utf8')
site=next(section for section in presets.values() if section.get('platform')=='"Web"')
web=Path(json.loads(site['export_path'])).parent
def b64(data):
    return base64.b64encode(data).decode('ascii')
def inline(name):
    return 'data:image/png;base64,' + b64((web/name).read_bytes())

html=(web/'index.html').read_text(encoding='utf8')
html=html.replace('lang="en"','lang="ko"').replace('Your browser does not support the canvas tag.', '이 브라우저는 캔버스를 지원하지 않습니다.').replace('Your browser does not support JavaScript.', '게임을 실행하려면 자바스크립트가 필요합니다.')
if 'id="load-logo"' not in html:
    html=html.replace('<progress id="status-progress">','<img id="load-logo" alt="임진크러시" src="logo.png" style="width:min(76vw,650px);margin-bottom:4vh"><progress id="status-progress" style="position:static;width:min(46vw,360px);accent-color:#ebbb59">')
(web/'logo.png').write_bytes(Path('assets/title.png').read_bytes())
(web/'index.html').write_text(html,encoding='utf8')
required = ['index.html', 'index.js', 'index.wasm', 'index.pck', 'index.png',
            'index.icon.png', 'index.apple-touch-icon.png', 'index.audio.worklet.js',
            'index.audio.position.worklet.js', 'logo.png']
for name in required:
    if not (web/name).is_file() or not (web/name).stat().st_size:
        raise SystemExit(f'Missing or empty Web file: {name}')
if 'const GODOT_THREADS_ENABLED = false;' not in html or 'id="load-logo"' not in html:
    raise SystemExit('Check the Godot Web template, thread settings and loading screen')
if args.web_only:
    raise SystemExit(0)

with zipfile.ZipFile(build/'ImjinCrush-Web.zip','w',zipfile.ZIP_DEFLATED) as out:
    for name in required:
        out.write(web/name, name)

for image in ['index.icon.png','index.apple-touch-icon.png','index.png','logo.png']:
    html=html.replace('"'+image+'"','"'+inline(image)+'"')
engine=(web/'index.js').read_text(encoding='utf8')
engine=engine.replace('if("serviceWorker"in navigator)', 'if(location.protocol!=="file:"&&"serviceWorker"in navigator)')
for suffix in ['audio.worklet.js','audio.position.worklet.js']:
    js=(web/('index.'+suffix)).read_text(encoding='utf8')
    engine=engine.replace('`${loadPath}.'+suffix+'`',json.dumps('data:text/javascript;base64,'+b64(js.encode())))
files={name:b64(gzip.compress((web/name).read_bytes(),compresslevel=5,mtime=0)) for name in ['index.pck','index.wasm']}
loader="""
const localGameFiles = """+json.dumps(files)+""";
async function loadLocalFile(file){
    const key=String(file).split('/').pop();
    if(!localGameFiles[key])return fetch(file);
    const raw=atob(localGameFiles[key]);
    const bytes=new Uint8Array(raw.length);
    for(let i=0;i<raw.length;i++)bytes[i]=raw.charCodeAt(i);
    const body=new Blob([bytes]).stream().pipeThrough(new DecompressionStream("gzip"));
    return new Response(body,{headers:{"Content-Type":key.endsWith("wasm")?"application/wasm":"application/octet-stream"}});
}
"""
assert 'fetch(file).then' in engine
engine=engine.replace('fetch(file).then','loadLocalFile(file).then')
html=html.replace('<script src="index.js"></script>','<script>'+loader+engine+'</script>')
(build/'임진크러시.html').write_text(html,encoding='utf8')
