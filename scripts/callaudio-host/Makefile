# Host tests for rootfs/callaudio (no phone, no modem): make -C scripts/callaudio-host test
# Needs the patched library source that scripts/build-callaudio.sh leaves in build/callaudio/src.
TOP := $(abspath ../..)
OUT ?= $(TOP)/build/callaudio/host
CMT ?= $(TOP)/build/callaudio/src
CA := $(TOP)/rootfs/callaudio
CFLAGS := -std=gnu11 -g -O1 -Wall -Wextra -fsanitize=address,undefined -fno-sanitize-recover=undefined
INC := -I$(CA) -I$(CMT) -I$(OUT)/inc -DHAVE_LINUX_CS_PROTOCOL_H=1
WRAP := $(foreach f,open ioctl mmap munmap malloc,-Wl,--wrap=$(f))
LIB := $(addprefix $(CMT)/,cmtspeech_nokiamodem.c cmtspeech_msgs.c cmtspeech_backend_common.c sal_debug.c)
CMT_TESTS := test_downlink_in_order test_downlink_swapped test_downlink_no_preference \
	test_timing_has_the_kernel_timestamp test_ramp

.PHONY: test test-framebuf test-micgain test-cmtspeech test-ramp test-link
test: test-framebuf test-micgain test-cmtspeech test-ramp test-link

$(OUT)/inc/linux/cs-protocol.h: $(TOP)/external/linux/include/uapi/linux/hsi/cs-protocol.h
	mkdir -p $(@D) && cp $< $@

# The library's own warnings are not ours: -w for it.
$(OUT)/libcmt.o: $(LIB) $(OUT)/inc/linux/cs-protocol.h
	cd $(OUT) && for f in $(LIB); do $(CC) $(CFLAGS) -w $(INC) -c $$f || exit 1; done
	cd $(OUT) && $(LD) -r -o $@ $(notdir $(LIB:.c=.o))

$(OUT)/test_cmtspeech: test_cmtspeech.c fakedev.c fakedev.h check.h $(OUT)/libcmt.o
	$(CC) $(CFLAGS) $(INC) -o $@ test_cmtspeech.c fakedev.c $(OUT)/libcmt.o $(WRAP)

test-cmtspeech: $(OUT)/test_cmtspeech
	@r=0; for t in $(CMT_TESTS); do $< $$t 2>$(OUT)/err || { r=1; echo "FAIL $$t"; \
		grep -m2 'failed\|ERROR: Addr\|runtime error' $(OUT)/err; }; done; exit $$r

$(OUT)/test_ramp: test_ramp.c fakedev.c fakedev.h check.h $(CA)/ramp.c $(CA)/ramp.h $(OUT)/libcmt.o
	$(CC) $(CFLAGS) $(INC) -o $@ test_ramp.c fakedev.c $(CA)/ramp.c $(OUT)/libcmt.o $(WRAP) -lpthread

test-ramp: $(OUT)/test_ramp
	$<

$(OUT)/test_framebuf: test_framebuf.c check.h $(CA)/framebuf.c $(CA)/framebuf.h
	mkdir -p $(OUT)
	$(CC) $(CFLAGS) $(INC) -o $@ test_framebuf.c $(CA)/framebuf.c

test-framebuf: $(OUT)/test_framebuf
	$<

$(OUT)/test_micgain: test_micgain.c check.h $(CA)/micgain.c $(CA)/micgain.h
	mkdir -p $(OUT)
	$(CC) $(CFLAGS) $(INC) -o $@ test_micgain.c $(CA)/micgain.c -lm

test-micgain: $(OUT)/test_micgain
	$<

$(OUT)/test_link: test_link.c fakedev.c fakedev.h check.h $(CA)/link.c $(CA)/link.h $(CA)/framebuf.c $(CA)/framebuf.h $(OUT)/libcmt.o
	$(CC) $(CFLAGS) $(INC) -o $@ test_link.c fakedev.c $(CA)/link.c $(CA)/framebuf.c $(OUT)/libcmt.o $(WRAP)

test-link: $(OUT)/test_link
	$<

# End to end with a private PipeWire; needs pipewire, wireplumber and headers here. Not in "test".
PW_CFLAGS = $(patsubst -I%,-isystem %,$(shell pkg-config --cflags libpipewire-0.3))
PW_LIBS = $(shell pkg-config --libs libpipewire-0.3)
$(OUT)/test_pipe: pipe_modem.c fakedev.c fakedev.h $(wildcard $(CA)/*.[ch]) $(OUT)/libcmt.o
	$(CC) $(CFLAGS) $(INC) $(PW_CFLAGS) -Dmain=callpipe_main -c -o $(OUT)/callpipe.o $(CA)/callpipe.c
	$(CC) $(CFLAGS) $(INC) -o $@ pipe_modem.c fakedev.c $(OUT)/callpipe.o $(CA)/link.c $(CA)/ramp.c \
		$(CA)/framebuf.c $(CA)/micgain.c $(OUT)/libcmt.o $(WRAP) $(PW_LIBS) -lpthread -lm

.PHONY: test-pipe test-pipe-move test-pipe-right
test-pipe: $(OUT)/test_pipe
	python3 -I pipe_test.py $<

test-pipe-move: $(OUT)/test_pipe
	python3 -I pipe_test.py $< move

test-pipe-right: $(OUT)/test_pipe
	python3 -I pipe_test.py $< right
