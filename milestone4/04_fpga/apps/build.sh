#!/bin/bash
# build.sh: assemble apps.s -> app_4b.hex (one 32-bit word per line, IMEM at 0x8000_0000)
set -e
cd "$(dirname "$0")"
llvm-mc -triple=riscv32 -mattr=-c,-relax -filetype=obj apps.s -o apps.o
ld.lld -m elf32lriscv -Ttext=0x80000000 -e _start apps.o -o apps.elf
llvm-objcopy -O binary -j .text apps.elf apps.bin
python3 -c "
import struct,sys
b=open('apps.bin','rb').read(); b+=bytes((-len(b))%4)
w=struct.unpack('<%dI'%(len(b)//4),b)
open('app_4b.hex','w').write(''.join('%08x\n'%x for x in w)); print(len(w),'words')"
llvm-objdump -d -M no-aliases apps.elf > apps.lst
