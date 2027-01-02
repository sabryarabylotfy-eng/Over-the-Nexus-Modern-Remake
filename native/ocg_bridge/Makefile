# Build the bridge against a local ocgcore checkout.
#   OCG_DIR   path to ygopro-core (default /tmp/ocg)
#   OCG_LIB   directory holding libocgcore.so (default $(OCG_DIR)/build)
#
# `make windows` cross-compiles libocgbridge.dll with mingw-w64. It needs
# libocgcore.dll.a (the import library) in OCG_LIB, which a mingw build of the
# core produces next to libocgcore.dll. The Windows target deliberately drops
# -fPIC and -Wl,-rpath: both are ELF concerns and rpath is rejected by the
# mingw linker.
OCG_DIR ?= /tmp/ocg
OCG_LIB ?= $(OCG_DIR)/build

CFLAGS ?= -O2 -fPIC -Wall
WIN_CC ?= x86_64-w64-mingw32-gcc
WIN_CFLAGS ?= -O2 -Wall

all: libocgbridge.so libocgbridge_test.so test_bridge test_trap_play test_shuffle test_audience test_seat test_host

libocgbridge.so: ocg_bridge.c ocg_audience.c ocg_audience.h ocg_seat.c ocg_seat.h ocg_host.c ocg_bridge.h ocg_shuffle.h
	$(CC) $(CFLAGS) -I$(OCG_DIR) -I. -shared -o $@ ocg_bridge.c ocg_audience.c ocg_seat.c ocg_host.c -L$(OCG_LIB) -locgcore -Wl,-rpath,$(OCG_LIB)

test_audience: test_audience.c ocg_audience.c ocg_audience.h ocg_bridge.h
	$(CC) $(CFLAGS) -I. -o $@ test_audience.c ocg_audience.c

test_seat: test_seat.c ocg_seat.c ocg_seat.h
	$(CC) $(CFLAGS) -I. -o $@ test_seat.c ocg_seat.c

test_host: test_host.c ocg_host.c ocg_seat.c ocg_audience.c ocg_seat.h ocg_audience.h ocg_bridge.h
	$(CC) $(CFLAGS) -I. -o $@ test_host.c ocg_host.c ocg_seat.c ocg_audience.c

test_shuffle: test_shuffle.c ocg_shuffle.h
	$(CC) $(CFLAGS) -I. -o $@ test_shuffle.c

libocgbridge_test.so: ocg_bridge.c ocg_bridge.h ocg_audience.c ocg_audience.h ocg_seat.c ocg_seat.h ocg_host.c
	$(CC) $(CFLAGS) -DOCG_BRIDGE_TESTING -I$(OCG_DIR) -I. -shared -o $@ ocg_bridge.c ocg_audience.c ocg_seat.c ocg_host.c -L$(OCG_LIB) -locgcore -Wl,-rpath,$(OCG_LIB)

test_bridge: test_bridge.c libocgbridge_test.so
	$(CC) $(CFLAGS) -DOCG_BRIDGE_TESTING -I$(OCG_DIR) -I. -o $@ test_bridge.c -L. -locgbridge_test -Wl,-rpath,'$$ORIGIN'

test_trap_play: test_trap_play.c libocgbridge_test.so
	$(CC) $(CFLAGS) -DOCG_BRIDGE_TESTING -I$(OCG_DIR) -I. -o $@ test_trap_play.c -L. -locgbridge_test -Wl,-rpath,'$$ORIGIN'

windows: libocgbridge.dll

libocgbridge.dll: ocg_bridge.c ocg_bridge.h ocg_audience.c ocg_audience.h ocg_seat.c ocg_seat.h ocg_host.c
	$(WIN_CC) $(WIN_CFLAGS) -I$(OCG_DIR) -I. -shared -Wl,--export-all-symbols -o $@ ocg_bridge.c ocg_audience.c ocg_seat.c ocg_host.c -L$(OCG_LIB) -locgcore

clean:
	rm -f libocgbridge.so libocgbridge_test.so test_bridge test_shuffle test_audience test_seat test_host libocgbridge.dll libocgbridge.dll.a *.o
.PHONY: all windows clean
