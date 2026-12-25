"""Combine the Flutter test frames into a gallery-only animated PNG."""
from pathlib import Path
from struct import pack, unpack
from zlib import crc32

def block(tag, data):
    return pack('>I', len(data)) + tag + data + pack('>I', crc32(tag + data))

frames = [Path(f'build/launch/{i}.png').read_bytes() for i in range(37)]
header = frames[0][:33]
result = bytearray(header + block(b'acTL', pack('>II', len(frames), 0)))
sequence = 0
for i, frame in enumerate(frames):
    assert frame[:33] == header
    width, height = unpack('>II', frame[16:24])
    delay = 1 if i < len(frames)-1 else 48
    result += block(b'fcTL', pack('>IIIIIHHBB', sequence, width, height, 0, 0, delay, 24, 0, 0))
    sequence += 1
    pos = 33
    while pos < len(frame):
        size = unpack('>I', frame[pos:pos+4])[0]
        if frame[pos+4:pos+8] == b'IDAT':
            data = frame[pos+8:pos+8+size]
            if i == 0:
                result += block(b'IDAT', data)
            else:
                result += block(b'fdAT', pack('>I', sequence) + data)
                sequence += 1
        pos += size + 12
Path('preview-output/launch.png').write_bytes(result + block(b'IEND', b''))
