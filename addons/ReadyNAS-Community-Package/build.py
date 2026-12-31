#!/usr/bin/env python3
"""Makes the one .bin file that FrontView can install. Usage: python build.py VERSION OUTPUT"""
import hashlib, io, pathlib, sys, tarfile, time
here = pathlib.Path(__file__).resolve().parent
parts = {'community': here / 'community', 'smb2': here.parent / 'ReadyNAS-SMB2-Addon',
         'diskhealth': here.parent / 'ReadyNAS-DiskHealth-Addon', 'lite': here.parent / 'ReadyNAS-Lite-Page'}
if not (parts['smb2'] / 'files/bin/SMB2/smbd').exists():
    sys.exit('Copy smbd and testparm into ReadyNAS-SMB2-Addon/files/bin/SMB2 first. They are in the source zip of the release.')
version, out = sys.argv[1], pathlib.Path(sys.argv[2])
files = {'install.sh': (here / 'package-install.sh').read_bytes()}
for name, root in parts.items():
    chosen = [root / 'install.sh', *(p for p in sorted((root / 'files').rglob('*')) if p.is_file())]
    if (root / 'MD5SUMS').exists(): chosen.append(root / 'MD5SUMS')
    for p in chosen: files[f'{name}/{p.relative_to(root).as_posix()}'] = p.read_bytes()
files['community/files/bin/COMMUNITY/frontview-tls-lan'] = (here / 'src/frontview-tls-lan').read_bytes()
files['MD5SUMS'] = ''.join(f'{hashlib.md5(b).hexdigest()}  {n}\n' for n, b in sorted(files.items())).encode()
buf = io.BytesIO()
with tarfile.open(fileobj=buf, mode='w', format=tarfile.USTAR_FORMAT) as t:
    for n, b in sorted(files.items()):
        i = tarfile.TarInfo(n); i.size = len(b); i.mtime = int(time.time())
        i.mode = 0o755 if n.endswith(('.sh', '.pl', '.remove')) or b[:4] == b'\x7fELF' else 0o644
        t.addfile(i, io.BytesIO(b))
tar = buf.getvalue()
# SPARC FrontView reads one 512-byte text header, then an ordinary tar
head = (f'addon::name=Community Edition,version={version},time={int(time.time())},size={len(tar)},'
        f'md5sum={hashlib.md5(tar).hexdigest()},unencrypted=1,skipreboot=1,api=1,arch=nsp\n').encode()
assert len(head) <= 512
out.write_bytes(head.ljust(512, b'\0') + tar)
print(out.name, out.stat().st_size, hashlib.sha256(out.read_bytes()).hexdigest())
