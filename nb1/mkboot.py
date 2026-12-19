#!/usr/bin/env python3
"""Build a flashable Nokia 8 (NB1) boot.img from a freshly built kernel.

usage: mkboot.py <Image.gz-dtb> <base boot.img> <out boot.img>

The base boot.img is YOUR OWN boot image backup (boot_a/boot_b) that already
contains the ramdisk you want to keep, e.g. OrangeFox + Magisk. Only the
kernel is replaced; header (v0), cmdline and ramdisk are kept byte for byte.

Magisk patches the kernel string "skip_initramfs" -> "want_initramfs" so the
ramdisk is used as rootfs on this system-as-root A/B device. A newly built
kernel does not have that patch, so it is re-applied here.
"""
import gzip, hashlib, struct, sys, zlib

src, base, out = sys.argv[1:4]

# 1. Kernel: gunzip, Magisk patch, re-gzip, re-append the DTBs.
d = open(src, 'rb').read()
z = zlib.decompressobj(31)
img = z.decompress(d)
dtbs = z.unused_data
if img.count(b'skip_initramfs') == 1:
    img = img.replace(b'skip_initramfs', b'want_initramfs')
elif img.count(b'want_initramfs') != 1:
    sys.exit('kernel has neither skip_initramfs nor want_initramfs')
kernel = gzip.compress(img, 9, mtime=0) + dtbs

# 2. Swap it into the base boot image (header v0).
b = open(base, 'rb').read()
assert b[:8] == b'ANDROID!', 'not an Android boot image'
ks, ka, rs, ra, ss, sa, ta, ps, ver = struct.unpack_from('<9I', b, 8)
assert ver == 0 and ss == 0, 'expected header v0 without second stage'
pg = lambda n: (n + ps - 1) // ps * ps
ramdisk = b[ps + pg(ks): ps + pg(ks) + rs]
hdr = bytearray(b[:ps])
struct.pack_into('<I', hdr, 8, len(kernel))
sha = hashlib.sha1()
for blob in (kernel, ramdisk, b''):
    sha.update(blob)
    sha.update(struct.pack('<I', len(blob)))
hdr[576:608] = sha.digest().ljust(32, b'\0')
o = (bytes(hdr) + kernel + b'\0' * (pg(len(kernel)) - len(kernel))
     + ramdisk + b'\0' * (pg(rs) - rs))
open(out, 'wb').write(o)
print('%s: %d bytes, kernel %d, ramdisk %d (kept)' % (out, len(o), len(kernel), rs))
