"""Recover the two original SFNTs from the approved WOFF1 files for GDI+.

The payload goes to a private font collection, never the Windows font store.
Inter is copyright 2020 The Inter Project Authors, SIL OFL 1.1. See the
copyright notice and license in the source HTML and in inter-OFL.txt.
"""
import base64
import hashlib
import json
from pathlib import Path
import re
import struct
import zlib


ROOT = Path(__file__).resolve().parent.parent
HTML = ROOT / 'docs/ui-preview/phase-5-bottom-left/GTA_RTS_Carbon_Compact_Orders.html'
DIGEST = 'f8ff901c2674956d39ef806f7091061cdb91993f53a9d4b7907ab693ca167e31'


def checksum(data):
    return sum(x for (x,) in struct.iter_unpack('>I', data)) & 0xffffffff


def unpack(woff, weight):
    signature, flavor, length, count, _, size = struct.unpack_from('>4sIIHHI', woff)
    if signature != b'wOFF' or flavor != 0x10000 or length != len(woff):
        raise ValueError('Expected TrueType in WOFF1')
    power = count.bit_length() - 1
    search_range = 16 << power
    font = bytearray(size)
    struct.pack_into('>IHHHH', font, 0, flavor, count, search_range, power, 16 * count - search_range)
    offset = 12 + 16 * count
    head = None
    style = None
    for i in range(count):
        tag, pos, stored, full, total = struct.unpack_from('>4sIIII', woff, 44 + 20 * i)
        table = woff[pos:pos + stored]
        if stored < full:
            table = zlib.decompress(table)
        if len(table) != full:
            raise ValueError(f'Bad WOFF length for {tag!r}')
        if tag == b'head':
            head = offset
            table = table[:8] + bytes(4) + table[12:]
        if tag == b'OS/2':
            style = struct.unpack_from('>H', table, 4)[0]
        table += bytes(-full % 4)
        if checksum(table) != total:
            raise ValueError(f'Bad WOFF checksum for {tag!r}')
        struct.pack_into('>4sIII', font, 12 + i * 16, tag, total, offset, full)
        font[offset:offset + len(table)] = table
        offset += len(table)
    if offset != size or head is None or style != weight:
        raise ValueError('Font length or weight mismatch')
    struct.pack_into('>I', font, head + 8, (0xb1b0afba - checksum(font)) & 0xffffffff)
    return base64.b64encode(font).decode('ascii')


if __name__ == '__main__':
    data = HTML.read_bytes()
    if len(data) != 544064 or hashlib.sha256(data).hexdigest() != DIGEST:
        raise ValueError('Unexpected Carbon design asset')
    faces = re.findall(rb'font-weight:(400|700);[^{}]*?data:font/woff;base64,([\w+/=]+)', data)
    if [int(weight) for weight, _ in faces] != [400, 700]:
        raise ValueError('Missing Inter Regular or Bold')
    print(json.dumps([unpack(base64.b64decode(face, validate=True), int(weight)) for weight, face in faces]))
