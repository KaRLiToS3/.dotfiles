CFLAGS += -O2 -Wall -Wextra -Wno-unused-parameter -fPIC $(shell pkg-config --cflags gtk+-3.0)
LDLIBS += $(shell pkg-config --libs gtk+-3.0)

hover-bridge.so: hover-bridge.c waybar_cffi_module.h
	$(CC) $(CFLAGS) -shared -o $@ $< $(LDLIBS)
