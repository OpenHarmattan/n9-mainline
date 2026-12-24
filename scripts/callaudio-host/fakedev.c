/* Linked with --wrap for open, ioctl, mmap, munmap and malloc. Reads and writes are real: the
 * library's descriptor is one end of a socket pair. Buffer layout as in cs_hsi_data_enable(). */
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdarg.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <unistd.h>
#include "fakedev.h"

uint8_t fake_page[4096] __attribute__((aligned(4096)));
int fake_modem = -1;
int fake_refuse;
unsigned int fake_opens;
unsigned int fake_configs;
static int fake_fd = -1;
static unsigned int rx_slot;

int __real_open(const char *path, int flags, ...);
int __real_ioctl(int fd, unsigned long req, void *arg);
void *__real_mmap(void *a, size_t n, int prot, int flags, int fd, off_t off);
int __real_munmap(void *a, size_t n);
void *__real_malloc(size_t n);

int __wrap_open(const char *path, int flags, ...)
{
	int sv[2];

	if (strcmp(path, CS_DEV_FILE_NAME))
		return __real_open(path, flags, 0600);
	if (fake_refuse) {
		errno = ENODEV;
		return -1;
	}
	fake_opens++;
	if (socketpair(AF_UNIX, SOCK_SEQPACKET, 0, sv))
		return -1;
	if (fake_modem >= 0)
		close(fake_modem);
	fake_fd = sv[0];
	fake_modem = sv[1];
	memset(fake_page, 0, sizeof(fake_page));
	return fake_fd;
}

int __wrap_ioctl(int fd, unsigned long req, void *arg)
{
	if (fd != fake_fd)
		return __real_ioctl(fd, req, arg);
	if (req == CS_GET_IF_VERSION) {
		*(unsigned int *)arg = CS_IF_VERSION;
	} else if (req == CS_CONFIG_BUFS) {
		struct cs_buffer_config *c = arg;
		unsigned int start = (sizeof(*FAKE_CFG) + 63) & ~63u, slot = (c->buf_size + 63) & ~63u;

		fake_configs++;
		memset(fake_page, 0, sizeof(fake_page));
		rx_slot = 0;
		FAKE_CFG->buf_size = c->buf_size;
		if (!c->buf_size)
			return 0;
		FAKE_CFG->rx_bufs = c->rx_bufs;
		FAKE_CFG->tx_bufs = c->tx_bufs;
		FAKE_CFG->rx_ptr_boundary = c->rx_bufs << 8;
		for (unsigned int i = 0; i < c->rx_bufs; i++)
			FAKE_CFG->rx_offsets[i] = start + i * slot;
		for (unsigned int i = 0; i < c->tx_bufs; i++)
			FAKE_CFG->tx_offsets[i] = start + (c->rx_bufs + i) * slot;
	}
	return 0;
}

void *__wrap_mmap(void *a, size_t n, int prot, int flags, int fd, off_t off)
{
	return fd >= 0 && fd == fake_fd ? fake_page : __real_mmap(a, n, prot, flags, fd, off);
}

int __wrap_munmap(void *a, size_t n)
{
	return a == fake_page ? 0 : __real_munmap(a, n);
}

/* New memory holds garbage, as it may on the phone. */
void *__wrap_malloc(size_t n)
{
	void *p = __real_malloc(n);

	return p ? memset(p, 0x5a, n) : p;
}

void fake_send(uint32_t cmd)
{
	if (write(fake_modem, &cmd, sizeof(cmd)) != sizeof(cmd))
		_exit(99);
}

uint32_t fake_next(int ms)
{
	struct pollfd p = { .fd = fake_modem, .events = POLLIN };
	uint32_t cmd;

	return poll(&p, 1, ms) == 1 && read(fake_modem, &cmd, 4) == 4 ? cmd : 0;
}

void fake_downlink(const uint8_t *frame, unsigned int len)
{
	unsigned int slot = rx_slot;

	memcpy(fake_page + FAKE_CFG->rx_offsets[slot % FAKE_CFG->rx_bufs], frame, len);
	rx_slot = (rx_slot + 1) % FAKE_CFG->rx_ptr_boundary;
	FAKE_CFG->rx_ptr = rx_slot;
	fake_send(CS_RX_DATA_RECEIVED | slot);
}
