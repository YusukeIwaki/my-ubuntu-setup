#!/usr/bin/env python3
"""Build Mozc config1.db (CUSTOM keymap) from keymap.tsv next to this script."""
import os
here = os.path.dirname(os.path.abspath(__file__))
data = open(os.path.join(here, 'keymap.tsv'), 'rb').read()
def varint(n):
    out = b''
    while True:
        b, n = n & 0x7f, n >> 7
        out += bytes([b | 0x80 if n else b])
        if not n:
            return out
# field 41 session_keymap = CUSTOM(0); field 42 custom_keymap_table
pb = varint(41 << 3) + varint(0) + varint(42 << 3 | 2) + varint(len(data)) + data
open(os.path.join(here, 'config1.db'), 'wb').write(pb)
print('wrote config1.db')
