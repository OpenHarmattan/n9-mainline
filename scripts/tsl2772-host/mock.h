/* SPDX-License-Identifier: GPL-2.0-only */
/* Just enough kernel for drivers/iio/light/tsl2772.c on the host, plus a simulated chip. */
#ifndef MOCK_H
#define MOCK_H
#include <assert.h>
#include <errno.h>
#include <limits.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>

typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef uint64_t u64;
typedef int16_t s16; typedef int32_t s32; typedef int64_t s64;
typedef u16 __le16;
typedef unsigned long kernel_ulong_t;
#define PAGE_SIZE 4096
#define BIT(n) (1UL << (n))
#define ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
#define max(a, b) ((a) > (b) ? (a) : (b))
#define min(a, b) ((a) < (b) ? (a) : (b))
#define USEC_PER_MSEC 1000
#define EPROBE_DEFER 517
static inline u16 le16_to_cpup(const __le16 *p) { u16 v; memcpy(&v, p, 2); return v; }
static inline s64 div_s64(s64 a, s32 b) { return a / b; }
#define MODULE_DEVICE_TABLE(a, b)
#define MODULE_AUTHOR(a)
#define MODULE_DESCRIPTION(a)
#define MODULE_LICENSE(a)
#define __maybe_unused __attribute__((unused))

/* Time only moves in sleeps. */
extern s64 now_us;
void usleep_range(unsigned long lo, unsigned long hi);
void msleep(unsigned int ms);
void fsleep(unsigned long us);
typedef s64 ktime_t;
static inline ktime_t ktime_get(void) { return now_us * 1000; }
static inline ktime_t ktime_add_us(ktime_t t, u64 us) { return t + us * 1000; }
static inline s64 ktime_us_delta(ktime_t a, ktime_t b) { return (a - b) / 1000; }
#define U16_MAX 65535

/* Locks: no recursion, no unlock without a lock. */
struct mutex { int held; };
extern int locks_held;
static inline void mutex_init(struct mutex *m) { m->held = 0; }
static inline void mutex_lock(struct mutex *m) { assert(!m->held); m->held = 1; locks_held++; }
static inline void mutex_unlock(struct mutex *m) { assert(m->held); m->held = 0; locks_held--; }

/* Devices */
struct device { void *drvdata; };
struct i2c_client { struct device dev; int irq; const char *name; };
struct i2c_device_id { const char *name; kernel_ulong_t driver_data; };
struct of_device_id { const char *compatible; };
struct dev_pm_ops { int (*suspend)(struct device *); int (*resume)(struct device *);
	int (*runtime_suspend)(struct device *); int (*runtime_resume)(struct device *); };
struct device_driver { const char *name; const struct of_device_id *of_match_table;
	const struct dev_pm_ops *pm; };
struct i2c_driver { struct device_driver driver; const struct i2c_device_id *id_table;
	int (*probe)(struct i2c_client *); };
#define module_i2c_driver(d) struct i2c_driver *the_driver = &d
extern int errors_logged;
void log_err(const char *fmt, ...);
#define dev_err(dev, ...) ((void)(dev), log_err(__VA_ARGS__))
#define dev_info(dev, ...) ((void)(dev), log_err(__VA_ARGS__))
#define dev_dbg(dev, ...) ((void)(dev))
#define dev_err_probe(dev, err, ...) ((void)(dev), log_err(__VA_ARGS__), (err))
static inline void *dev_get_drvdata(const struct device *d) { return d->drvdata; }
static inline void *dev_get_platdata(const struct device *d) { (void)d; return NULL; }
static inline void i2c_set_clientdata(struct i2c_client *c, void *p) { c->dev.drvdata = p; }
const struct i2c_device_id *i2c_client_get_device_id(const struct i2c_client *c);
int devm_add_action_or_reset(struct device *dev, void (*fn)(void *), void *data);

/* Properties */
bool device_property_present(const struct device *dev, const char *name);
int device_property_count_u32(const struct device *dev, const char *name);
int device_property_read_u32_array(const struct device *dev, const char *name, u32 *v, size_t n);
#define device_property_read_u32(dev, name, v) \
	device_property_read_u32_array(dev, name, (u32 *)(v), 1)

/* Bus */
int i2c_smbus_read_byte_data(struct i2c_client *c, u8 reg);
int i2c_smbus_write_byte_data(struct i2c_client *c, u8 reg, u8 val);
int i2c_smbus_write_byte(struct i2c_client *c, u8 val);

/* Regulators */
struct regulator_bulk_data { const char *supply; };
int devm_regulator_bulk_get(struct device *dev, int n, struct regulator_bulk_data *s);
int regulator_bulk_enable(int n, struct regulator_bulk_data *s);
int regulator_bulk_disable(int n, struct regulator_bulk_data *s);

/* Interrupts */
typedef int irqreturn_t;
#define IRQ_HANDLED 1
#define IRQF_TRIGGER_FALLING 2
#define IRQF_ONESHOT 0x2000
int devm_request_threaded_irq(struct device *dev, int irq, void *hard,
			      irqreturn_t (*fn)(int, void *), unsigned long flags,
			      const char *name, void *data);

void disable_irq(int irq);
void enable_irq(int irq);

/* Runtime PM: suspends by itself when time passes */
extern struct pm { int usage; bool enabled, active, busy, autosuspend; int delay_ms; s64 last_busy;
	int suspends, resumes; } pm;
int pm_runtime_set_active(struct device *dev);
void pm_runtime_set_autosuspend_delay(struct device *dev, int ms);
void pm_runtime_use_autosuspend(struct device *dev);
void pm_runtime_dont_use_autosuspend(struct device *dev);
void pm_runtime_enable(struct device *dev);
void pm_runtime_disable(struct device *dev);
int pm_runtime_resume_and_get(struct device *dev);
int pm_runtime_put_autosuspend(struct device *dev);
int pm_runtime_put_sync_suspend(struct device *dev);
void pm_runtime_put_noidle(struct device *dev);
int pm_runtime_force_suspend(struct device *dev);
int pm_runtime_force_resume(struct device *dev);
#define DEFINE_RUNTIME_DEV_PM_OPS(name, s, r, i) const struct dev_pm_ops name = { \
	pm_runtime_force_suspend, pm_runtime_force_resume, s, r }
#define pm_ptr(p) (p)

/* sysfs */
struct attribute { const char *name; };
struct attribute_group { struct attribute **attrs; };
struct device_attribute { struct attribute attr;
	ssize_t (*show)(struct device *, struct device_attribute *, char *);
	ssize_t (*store)(struct device *, struct device_attribute *, const char *, size_t); };
#define DEVICE_ATTR_RW(n) struct device_attribute dev_attr_##n = { { #n }, n##_show, n##_store }
#define DEVICE_ATTR_WO(n) struct device_attribute dev_attr_##n = { { #n }, NULL, n##_store }
int scnprintf(char *buf, size_t size, const char *fmt, ...);
int kstrtou16(const char *s, int base, u16 *v);
int kstrtobool(const char *s, bool *v);
char *get_options(const char *str, int nints, int *ints);

/* IIO */
enum iio_chan_type { IIO_LIGHT, IIO_INTENSITY, IIO_PROXIMITY };
enum iio_event_type { IIO_EV_TYPE_THRESH };
enum iio_event_direction { IIO_EV_DIR_EITHER, IIO_EV_DIR_RISING, IIO_EV_DIR_FALLING };
enum iio_event_info { IIO_EV_INFO_ENABLE, IIO_EV_INFO_VALUE, IIO_EV_INFO_PERIOD };
enum { IIO_CHAN_INFO_RAW, IIO_CHAN_INFO_PROCESSED, IIO_CHAN_INFO_CALIBSCALE,
       IIO_CHAN_INFO_CALIBBIAS, IIO_CHAN_INFO_INT_TIME };
#define IIO_VAL_INT 1
#define IIO_VAL_INT_PLUS_MICRO 2
#define IIO_AVAIL_LIST 1
#define IIO_AVAIL_RANGE 2
#define INDIO_DIRECT_MODE 1
struct iio_event_spec { enum iio_event_type type; enum iio_event_direction dir;
	unsigned long mask_separate; };
struct iio_chan_spec { enum iio_chan_type type; int channel; unsigned indexed:1;
	unsigned long info_mask_separate, info_mask_separate_available;
	const struct iio_event_spec *event_spec; unsigned int num_event_specs; };
struct iio_dev;
struct iio_info {
	const struct attribute_group *attrs;
	int (*read_raw)(struct iio_dev *, struct iio_chan_spec const *, int *, int *, long);
	int (*read_avail)(struct iio_dev *, struct iio_chan_spec const *, const int **, int *,
			  int *, long);
	int (*write_raw)(struct iio_dev *, struct iio_chan_spec const *, int, int, long);
	int (*read_event_value)(struct iio_dev *, const struct iio_chan_spec *, enum iio_event_type,
				enum iio_event_direction, enum iio_event_info, int *, int *);
	int (*write_event_value)(struct iio_dev *, const struct iio_chan_spec *,
				 enum iio_event_type, enum iio_event_direction,
				 enum iio_event_info, int, int);
	int (*read_event_config)(struct iio_dev *, const struct iio_chan_spec *,
				 enum iio_event_type, enum iio_event_direction);
	int (*write_event_config)(struct iio_dev *, const struct iio_chan_spec *,
				  enum iio_event_type, enum iio_event_direction, bool);
};
struct iio_dev { struct device dev; const struct iio_info *info; int modes; const char *name;
	const struct iio_chan_spec *channels; int num_channels; void *priv; };
#define iio_priv(d) ((d)->priv)
/* The driver's sysfs callbacks get the IIO device's struct device, its first member. */
#define dev_to_iio_dev(d) ((struct iio_dev *)(d))
struct iio_dev *devm_iio_device_alloc(struct device *dev, int size);
int devm_iio_device_register(struct device *dev, struct iio_dev *d);
static inline s64 iio_get_time_ns(const struct iio_dev *d) { (void)d; return now_us * 1000; }
#define IIO_UNMOD_EVENT_CODE(type, ch, ev, dir) ((u64)(type) << 8 | (dir))
int iio_push_event(struct iio_dev *d, u64 code, s64 ts);

/* The simulated world and chip, for the tests */
extern struct sim {
	int id;
	double ch0, ch1;	/* counts per ms of integration at gain 1 */
	int prox;
	u8 regs[32];
	int powered;		/* supply enable count */
	bool adc_valid, prx_valid;
	bool sticky_valid;	/* valid bits survive a restart */
	bool stuck;		/* never finishes a measurement */
	s64 started_us;
	int fail_reg;		/* reads and writes of this register fail, -1 none */
	int fail_register;	/* error for the IIO registration */
	int fail_enable;	/* error for the next supply enables */
	int offline_access;	/* bus accesses without power */
	int chip_starts;
	int reads;
} sim;
extern struct prop { const char *name; int n; u32 v[32]; } props[8];
void sim_reset(void);
void devm_release(void);
#endif
