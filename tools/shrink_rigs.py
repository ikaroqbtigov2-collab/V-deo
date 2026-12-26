"""Copies the exported rigs (models/rigs) for the web pages of the emotes, with pictures of at most 512 px.
Usage: python3 tools/shrink_rigs.py Ima_Charlie Fulgor_Pim ...   ->  docs/animacoes/elenco/<name>.glb"""
import io, json, struct, sys
from pathlib import Path
from PIL import Image
root = Path(__file__).resolve().parent.parent
for name in sys.argv[1:]:
    raw = (root / f'models/rigs/{name}.glb').read_bytes()
    size = struct.unpack('<I', raw[12:16])[0]
    doc, data = json.loads(raw[20:20 + size]), raw[28 + size:]
    pictures = {i['bufferView']: i for i in doc.get('images', [])}
    out = b''
    for n, view in enumerate(doc['bufferViews']):
        part = data[view.get('byteOffset', 0):view.get('byteOffset', 0) + view['byteLength']]
        if n in pictures:
            im = Image.open(io.BytesIO(part))
            im.thumbnail((512, 512))
            b = io.BytesIO()
            im.save(b, 'PNG', optimize=True)
            part = b.getvalue()
        out += b'\0' * (-len(out) % 4)
        view['byteOffset'], view['byteLength'] = len(out), len(part)
        out += part
    out += b'\0' * (-len(out) % 4)
    doc['buffers'][0]['byteLength'] = len(out)
    head = json.dumps(doc, separators=(',', ':')).encode()
    head += b' ' * (-len(head) % 4)
    (root / f'docs/animacoes/elenco/{name}.glb').write_bytes(struct.pack('<4sII', b'glTF', 2, 28 + len(head) + len(out)) + struct.pack('<I4s', len(head), b'JSON') + head + struct.pack('<I4s', len(out), b'BIN\0') + out)
    print(name, len(raw), '->', 28 + len(head) + len(out))
