// Minimal zip writer (deflate), enough for map packages. Deterministic: no timestamps.
import { deflateRawSync, crc32 } from 'node:zlib';

export function zip(files) {          // [{ name, data: Buffer }]
  const parts = [], dir = [];
  let at = 0;
  for (const { name, data } of files) {
    const n = Buffer.from(name), z = deflateRawSync(data, { level: 9 }), stored = z.length >= data.length, body = stored ? data : z;
    const h = Buffer.alloc(30);
    h.writeUInt32LE(0x04034b50, 0); h.writeUInt16LE(20, 4); h.writeUInt16LE(0x0800, 6); h.writeUInt16LE(stored ? 0 : 8, 8);
    h.writeUInt16LE(0, 10); h.writeUInt16LE(0x21, 12);
    h.writeUInt32LE(crc32(data), 14); h.writeUInt32LE(body.length, 18); h.writeUInt32LE(data.length, 22); h.writeUInt16LE(n.length, 26);
    const c = Buffer.alloc(46);
    c.writeUInt32LE(0x02014b50, 0); c.writeUInt16LE(20, 4); h.copy(c, 6, 4, 30); c.writeUInt32LE(at, 42);
    parts.push(h, n, body); dir.push(c, n);
    at += 30 + n.length + body.length;
  }
  const D = Buffer.concat(dir), e = Buffer.alloc(22);
  e.writeUInt32LE(0x06054b50, 0); e.writeUInt16LE(files.length, 8); e.writeUInt16LE(files.length, 10); e.writeUInt32LE(D.length, 12); e.writeUInt32LE(at, 16);
  return Buffer.concat([...parts, D, e]);
}
