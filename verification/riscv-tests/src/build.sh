set -e
T=/tmp/riscv-tests/isa; O=/tmp/rt/build
for suite in rv32ui rv32um; do
 for f in $T/$suite/*.S; do n=$(basename $f .S); out=$O/$suite-$n
  clang --target=riscv32 -march=rv32im -mabi=ilp32 -nostdlib -mno-relax -I/tmp/rt/env -I$T/macros/scalar -c $f -o $out.o 2>$out.err || { echo "COMPILE FAIL $suite-$n"; continue; }
  ld.lld -T /tmp/rt/link.ld $out.o -o $out.elf 2>>$out.err || { echo "LINK FAIL $suite-$n"; continue; }
  llvm-objcopy -O binary -j .text $out.elf $out.text.bin
  llvm-objcopy -O binary -j .data $out.elf $out.data.bin 2>/dev/null || true
 done
done
