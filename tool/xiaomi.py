"""Read Xiaomi-controller captures from SmartIR, never an app or cloud API."""
import base64
import re
import struct


def unpack(data):
    # Heatshrink, 11-bit window and 4-bit length. Every token is MSB first.
    bits = ''.join(f'{b:08b}' for b in data)
    pos = 0
    out = bytearray()
    while len(bits) - pos >= 9:
        if bits[pos] == '1':
            out.append(int(bits[pos + 1:pos + 9], 2))
            pos += 9
        else:
            if pos + 16 > len(bits):
                raise ValueError('Partial reference')
            distance = int(bits[pos + 1:pos + 12], 2) + 1
            length = int(bits[pos + 12:pos + 16], 2) + 1
            if distance > len(out):
                raise ValueError('Invalid reference')
            for _ in range(length):
                out.append(out[-distance])
            pos += 16
        if len(out) > 16384:
            raise ValueError('Oversized capture')
    if '1' in bits[pos:]:
        raise ValueError('Trailing data')
    return out.rstrip(b'\0')


def decode_xiaomi(value):
    # Older Daikin exports append redundant padding.
    encoded = value.strip().rstrip('=')
    data = base64.b64decode(encoded + '=' * (-len(encoded) % 4), validate=True)
    if data.startswith(b'\x67\xa5'):
        if len(data) < 68:
            raise ValueError('Missing pulse table')
        count, *table = struct.unpack_from('<H16I', data, 2)
        if len(data) != 68 + (count + 1) // 2:
            raise ValueError('Unexpected pulse count')
        pulses = [table[i] for b in data[68:] for i in (b & 15, b >> 4)][:count]
    else:
        text = unpack(data)
        if not re.fullmatch(rb'[0-9]+(,[0-9]+)+', text):
            raise ValueError('Invalid timing list')
        pulses = [int(x) for x in text.split(b',')]
    if len(pulses) % 2 == 0:
        pulses.pop()  # Idle time after the last mark.
    if len(pulses) < 7 or min(pulses) < 50:
        raise ValueError('Truncated pulse')
    return pulses
