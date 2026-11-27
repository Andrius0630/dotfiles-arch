#!/usr/bin/env python3

python3 - <<'EOF'
import os, stat
n = 0
for root, dirs, files in os.walk(os.path.expanduser('~')):
    for f in files:
        p = os.path.join(root, f)
        try:
            st = os.lstat(p)
            if not stat.S_ISREG(st.st_mode) or st.st_mode & stat.S_IXUSR:
                continue
            with open(p, 'rb') as fh:
                magic = fh.read(4)
            if magic[:2] == b'#!' or magic == b'\x7fELF':
                os.chmod(p, st.st_mode | stat.S_IXUSR)
                n += 1
        except OSError:
            pass
print(f'restored +x on {n} files')
EOF
