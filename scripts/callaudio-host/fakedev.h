/* A stand-in for the kernel's /dev/cmt_speech and the modem behind it. */
#ifndef FAKEDEV_H
#define FAKEDEV_H
#include <stdint.h>
#include <linux/cs-protocol.h>

extern uint8_t fake_page[4096];		/* the page the driver shares */
extern int fake_modem;			/* the modem's end: commands as the driver sees them */
extern int fake_refuse;			/* open() fails, as while the modem restarts */
extern unsigned int fake_opens;
extern unsigned int fake_configs;	/* CS_CONFIG_BUFS calls */

#define FAKE_CFG ((struct cs_mmap_config_block *)fake_page)

void fake_send(uint32_t cmd);		/* a command for the library to read */
uint32_t fake_next(int ms);		/* the library's next command, 0 if none */
void fake_downlink(const uint8_t *frame, unsigned int len);	/* header and payload */
#endif
