# Build the bridge against a local ocgcore checkout.
#   OCG_DIR   path to ygopro-core (default /tmp/ocg)
#   OCG_LIB   directory holding libocgcore.so (default $(OCG_DIR)/build)
OCG_DIR ?= /tmp/ocg
OCG_LIB ?= $(OCG_DIR)/build

CFLAGS ?= -O2 -fPIC -Wall
all: libocgbridge.so test_bridge test_shuffle

libocgbridge.so: ocg_bridge.c ocg_bridge.h
	$(CC) $(CFLAGS) -I$(OCG_DIR) -shared -o $@ ocg_bridge.c -L$(OCG_LIB) -locgcore -Wl,-rpath,$(OCG_LIB)

test_shuffle: test_shuffle.c ocg_shuffle.h
	$(CC) $(CFLAGS) -I. -o $@ test_shuffle.c

test_bridge: test_bridge.c libocgbridge.so
	$(CC) $(CFLAGS) -I$(OCG_DIR) -I. -o $@ test_bridge.c -L. -locgbridge -Wl,-rpath,'$$ORIGIN'

clean:
	rm -f libocgbridge.so test_bridge test_shuffle *.o
.PHONY: all clean
