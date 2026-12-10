#!/usr/bin/env python3
from pathlib import Path
import sys, zipfile, tempfile, os

if len(sys.argv) != 2:
    raise SystemExit('usage: patch-dash-fox-addons.py <vendor/recovery>')
root = Path(sys.argv[1]) / 'FoxExtras' / 'FFiles'
marker = '# DASH_PERSIST_SPLASH_LIFECYCLE'

def rewrite_zip(path: Path, transform):
    with zipfile.ZipFile(path, 'r') as zin:
        infos = zin.infolist()
        blobs = {i.filename: zin.read(i.filename) for i in infos}
    key = 'META-INF/com/google/android/update-binary'
    src = blobs[key].decode('utf-8')
    dst = transform(src)
    if dst == src:
        if marker in src:
            print(f'[dash14] addon already patched: {path.name}')
            return
        raise SystemExit(f'no patch applied to {path}')
    blobs[key] = dst.encode('utf-8')
    fd, tmpname = tempfile.mkstemp(prefix=path.name+'.', suffix='.tmp', dir=str(path.parent))
    os.close(fd)
    try:
        with zipfile.ZipFile(tmpname, 'w') as zout:
            for i in infos:
                zout.writestr(i, blobs[i.filename])
        os.replace(tmpname, path)
    finally:
        if os.path.exists(tmpname): os.unlink(tmpname)
    print(f'[dash14] patched addon: {path.name}')

def reset_transform(s):
    if marker in s: return s
    anchor='rm -rf $FOX_SETTINGS/.navbar\n'
    if anchor not in s: raise SystemExit('OF_reset anchor missing')
    return s.replace(anchor, anchor + marker+'\nrm -rf $FOX_SETTINGS/.splash\n', 1)

def delfiles_transform(s):
    if marker in s: return s
    anchor='rm -rf $FOX_SETTINGS/.navbar\n'
    if anchor not in s: raise SystemExit('OF_DelFiles anchor missing')
    return s.replace(anchor, anchor + marker+'\nrm -rf $FOX_SETTINGS/.splash\n', 1)

def backup_transform(s):
    if marker in s: return s
    anchor="\techo '\t rm -rf $fox_settings\"/\".navbar' >> $U\n"
    if anchor not in s: raise SystemExit('OF_backup restore anchor missing')
    s=s.replace(anchor, anchor + "\techo '"+marker+"' >> $U\n\techo '\t rm -rf $fox_settings\"/\".splash' >> $U\n", 1)
    anchor='\tcp -af $SRC_S/.navbar $DEST_S/\n'
    if anchor not in s: raise SystemExit('OF_backup copy anchor missing')
    s=s.replace(anchor, anchor + '\tcp -af $SRC_S/.splash $DEST_S/\n', 1)
    return s

rewrite_zip(root/'OF_reset'/'OF_reset.zip', reset_transform)
rewrite_zip(root/'OF_DelFiles'/'OF_DelFiles.zip', delfiles_transform)
rewrite_zip(root/'OF_backup_settings'/'OF_backup_settings.zip', backup_transform)
