// SPDX-License-Identifier: GPL-2.0-only
/* Host tests for tsl2772.c, which the runner compiles into this file. */
#include "mock.h"
#include DRIVER

s64 now_us;
int errors_logged, locks_held;
struct pm pm;
static int irq_depth;
struct sim sim;
struct prop props[8];
static struct i2c_client client;
static const char *client_id;
static struct iio_dev *iio;
static irqreturn_t (*irq_fn)(int, void *);
static void *irq_data;
static bool verbose;

#define EQ(a, b) do { long _a = (a), _b = (b); if (_a != _b) { \
	fprintf(stderr, "%s:%d: %s is %ld, want %ld\n", __func__, __LINE__, #a, _a, _b); \
	exit(1); } } while (0)


/* ---- kernel ---- */
void log_err(const char *fmt, ...)
{
	va_list ap;

	errors_logged++;
	if (!verbose)
		return;
	va_start(ap, fmt);
	vfprintf(stderr, fmt, ap);
	va_end(ap);
}
const struct i2c_device_id *i2c_client_get_device_id(const struct i2c_client *c)
{
	const struct i2c_device_id *id;

	for (id = the_driver->id_table; id->name; id++)
		if (!strcmp(id->name, client_id))
			return id;
	return NULL;
}
static struct { void (*fn)(void *); void *data; } actions[16];
static int nactions;
static int add_action(void (*fn)(void *), void *data)
{
	assert(nactions < 16);
	actions[nactions].fn = fn;
	actions[nactions++].data = data;
	return 0;
}
int devm_add_action_or_reset(struct device *dev, void (*fn)(void *), void *data)
{
	return add_action(fn, data);
}
void devm_release(void)
{
	while (nactions) {
		nactions--;
		actions[nactions].fn(actions[nactions].data);
	}
}
static const struct prop *find(const char *name)
{
	for (unsigned int i = 0; i < ARRAY_SIZE(props); i++)
		if (props[i].name && !strcmp(props[i].name, name))
			return &props[i];
	return NULL;
}
bool device_property_present(const struct device *dev, const char *name) { return find(name); }
int device_property_count_u32(const struct device *dev, const char *name)
{
	return find(name) ? find(name)->n : -EINVAL;
}
int device_property_read_u32_array(const struct device *dev, const char *name, u32 *v, size_t n)
{
	const struct prop *p = find(name);

	if (!p)
		return -EINVAL;
	if ((size_t)p->n < n)
		return -EOVERFLOW;
	memcpy(v, p->v, n * sizeof(*v));
	return 0;
}
int devm_regulator_bulk_get(struct device *dev, int n, struct regulator_bulk_data *s) { return 0; }
int regulator_bulk_enable(int n, struct regulator_bulk_data *s)
{
	if (sim.fail_enable)
		return sim.fail_enable;
	if (!sim.powered++)
		memset(sim.regs, 0, sizeof(sim.regs));
	return 0;
}
int regulator_bulk_disable(int n, struct regulator_bulk_data *s)
{
	assert(sim.powered > 0);
	if (!--sim.powered)
		sim.adc_valid = sim.prx_valid = false;
	return 0;
}
int devm_request_threaded_irq(struct device *dev, int irq, void *hard,
			      irqreturn_t (*fn)(int, void *), unsigned long flags,
			      const char *name, void *data)
{
	irq_depth = 0;
	irq_fn = fn;
	irq_data = data;
	return 0;
}
int scnprintf(char *buf, size_t size, const char *fmt, ...)
{
	va_list ap;
	int n;

	va_start(ap, fmt);
	n = vsnprintf(buf, size, fmt, ap);
	va_end(ap);
	return min(n, (int)size - 1);
}
int kstrtou16(const char *s, int base, u16 *v) { *v = strtoul(s, NULL, base); return 0; }
int kstrtobool(const char *s, bool *v) { *v = *s == '1'; return 0; }
char *get_options(const char *str, int nints, int *ints)
{
	char *end = (char *)str;
	int n = 0;

	while (*str && n + 1 < nints) {
		ints[++n] = strtol(str, &end, 0);
		if (*end != ',')
			break;
		str = end + 1;
	}
	ints[0] = n;
	return end;
}
struct iio_dev *devm_iio_device_alloc(struct device *dev, int size)
{
	free(iio ? iio->priv : NULL);
	free(iio);
	iio = calloc(1, sizeof(*iio));
	iio->priv = calloc(1, size);
	return iio;
}
int devm_iio_device_register(struct device *dev, struct iio_dev *d) { return sim.fail_register; }
int iio_push_event(struct iio_dev *d, u64 code, s64 ts) { return 0; }

void disable_irq(int irq) { irq_depth++; }
void enable_irq(int irq) { assert(irq_depth > 0); irq_depth--; }

static int pm_suspend_now(void)
{
	int ret;

	pm.busy = true;
	ret = the_driver->driver.pm->runtime_suspend(&client.dev);
	pm.busy = false;
	EQ(ret, 0);		/* an error would block runtime PM for good */
	pm.active = false;
	pm.suspends++;
	return 0;
}
static int pm_resume_now(void)
{
	int ret;

	pm.busy = true;
	ret = the_driver->driver.pm->runtime_resume(&client.dev);
	pm.busy = false;
	pm.active = !ret;
	pm.resumes++;
	return ret;
}
static void pm_time(void)
{
	/* With the locks held, the suspend work would wait for them. */
	if (pm.enabled && pm.active && !pm.busy && !pm.usage && !locks_held &&
	    now_us >= pm.last_busy + (pm.autosuspend ? pm.delay_ms * 1000 : 0))
		pm_suspend_now();
}
int pm_runtime_set_active(struct device *dev) { assert(!pm.enabled); pm.active = true; return 0; }
void pm_runtime_set_autosuspend_delay(struct device *dev, int ms) { pm.delay_ms = ms; }
void pm_runtime_use_autosuspend(struct device *dev) { pm.autosuspend = true; }
void pm_runtime_dont_use_autosuspend(struct device *dev) { pm.autosuspend = false; }
void pm_runtime_enable(struct device *dev) { assert(!pm.enabled); pm.enabled = true; }
void pm_runtime_disable(struct device *dev) { assert(pm.enabled); pm.enabled = false; }
int pm_runtime_resume_and_get(struct device *dev)
{
	int ret = 0;

	assert(pm.enabled);
	pm.usage++;
	if (!pm.active)
		ret = pm_resume_now();
	if (ret)
		pm.usage--;
	return ret;
}
void pm_runtime_put_noidle(struct device *dev) { assert(pm.usage > 0); pm.usage--; }
int pm_runtime_put_autosuspend(struct device *dev)
{
	pm.last_busy = now_us;
	pm_runtime_put_noidle(dev);
	return 0;
}
int pm_runtime_put_sync_suspend(struct device *dev)
{
	pm_runtime_put_noidle(dev);
	return pm.usage ? 0 : pm_suspend_now();
}
static bool pm_slept;
int pm_runtime_force_suspend(struct device *dev)
{
	pm_runtime_disable(dev);
	pm_slept = pm.active;
	return pm.active ? pm_suspend_now() : 0;
}
int pm_runtime_force_resume(struct device *dev)
{
	int ret = pm_slept && pm.usage ? pm_resume_now() : 0;

	pm_runtime_enable(dev);
	return ret;
}

/* ---- chip ---- */
static u16 count(double per_ms, double ms, int full)
{
	static const int gain[] = { 1, 8, 16, 120 };
	double v = per_ms * ms * gain[sim.regs[0x0f] & 3];

	return v > full ? full : v;
}
static void sim_run(void)
{
	int cycles = 256 - sim.regs[0x01], prox_cycles = 256 - sim.regs[0x02];
	double ms = cycles * 2.72;
	int full = min(cycles * 1024 - 1, 65535);
	u16 v;

	if (!sim.powered || (sim.regs[0] & 7) != 7 || sim.stuck)
		return;
	/*
	 * Datasheet AV02-2867EN: 2.72 ms after power-on, proximity pulses and
	 * conversion, 2.72 ms more, then light. A step takes up to 2.90 ms.
	 */
	if (now_us - sim.started_us >= 2900 + sim.regs[0x0e] * 17 + prox_cycles * 2900) {
		sim.prx_valid = true;
		sim.regs[0x18] = sim.prox;
		sim.regs[0x19] = sim.prox >> 8;
	}
	if (now_us - sim.started_us >=
	    sim.regs[0x0e] * 17 + (2 + prox_cycles + cycles) * 2900) {
		sim.adc_valid = true;
		v = count(sim.ch0, ms, full);
		sim.regs[0x14] = v;
		sim.regs[0x15] = v >> 8;
		v = count(sim.ch1, ms, full);
		sim.regs[0x16] = v;
		sim.regs[0x17] = v >> 8;
	}
}
void usleep_range(unsigned long lo, unsigned long hi)
{
	assert(lo <= hi);
	now_us += lo;
	sim_run();
	pm_time();
}
void fsleep(unsigned long us) { usleep_range(us, us); }
void msleep(unsigned int ms) { usleep_range(ms * 1000, ms * 1000); }

static int access(int reg)
{
	if (!sim.powered) {
		sim.offline_access++;
		return -EREMOTEIO;
	}
	return reg == sim.fail_reg ? -EREMOTEIO : 0;
}
int i2c_smbus_read_byte_data(struct i2c_client *c, u8 cmd)
{
	int reg = cmd & 0x1f, ret = access(reg);

	assert(cmd & 0x80);
	if (ret)
		return ret;
	sim.reads++;
	sim_run();
	if (reg == 0x12)
		return sim.id;
	if (reg == 0x13)
		return sim.adc_valid | sim.prx_valid << 1;
	return sim.regs[reg];
}
int i2c_smbus_write_byte_data(struct i2c_client *c, u8 cmd, u8 val)
{
	int reg = cmd & 0x1f, ret = access(reg);

	assert(cmd & 0x80);
	if (ret)
		return ret;
	if (reg == 0 && (val & 7) != 7 && !sim.sticky_valid)
		sim.adc_valid = sim.prx_valid = false; /* old counts stay readable */
	if (reg == 0 && (val & 7) == 7 && (sim.regs[0] & 7) != 7) {
		sim.started_us = now_us;
		sim.chip_starts++;
	}
	sim.regs[reg] = val;
	return 0;
}
int i2c_smbus_write_byte(struct i2c_client *c, u8 val) { return access(-2); }

/* ---- helpers ---- */
void sim_reset(void)
{
	memset(&sim, 0, sizeof(sim));
	memset(props, 0, sizeof(props));
	memset(&client, 0, sizeof(client));
	client.name = client_id = "apds9900";
	client.irq = 1;
	sim.id = 0x29;
	sim.fail_reg = -1;
	sim.ch0 = 100;
	sim.ch1 = 30;
	sim.prox = 300;
	errors_logged = 0;
	memset(&pm, 0, sizeof(pm));
}
#define N9_ROWS 2143409, 4094339, 458689, 824355
static void n9(void)
{
	props[0] = (struct prop){ "amstaos,lux-coefficients", 4, { N9_ROWS } };
}
static int probe(void)
{
	int ret = the_driver->probe(&client);

	if (ret)
		devm_release();
	return ret;
}
static void start(void) { assert(!probe()); msleep(100); }
static void stop(void)
{
	devm_release();
	assert(!sim.powered && !sim.offline_access && !locks_held);
	assert(!pm.usage && !pm.enabled);
}
static const struct iio_chan_spec *chan(enum iio_chan_type type, int n)
{
	for (int i = 0; i < iio->num_channels; i++)
		if (iio->channels[i].type == type && iio->channels[i].channel == n)
			return &iio->channels[i];
	abort();
}
static int rd(enum iio_chan_type type, int n, long mask)
{
	int val = -12345, val2 = 0;
	int ret = iio->info->read_raw(iio, chan(type, n), &val, &val2, mask);

	return ret < 0 ? ret : val;
}
static int lux(void) { return rd(IIO_LIGHT, 0, IIO_CHAN_INFO_PROCESSED); }
static int raw(int n) { return rd(IIO_INTENSITY, n, IIO_CHAN_INFO_RAW); }
static int prox(void) { return rd(IIO_PROXIMITY, 0, IIO_CHAN_INFO_RAW); }

/* ---- tests ---- */
static void test_errors(void)
{
	sim_reset();
	start();
	assert(lux() > 0 && raw(0) > 0 && raw(1) > 0);
	EQ(prox(), 300);
	sim.fail_reg = 0x13;	/* STATUS */
	EQ(lux(), -EREMOTEIO);
	EQ(raw(0), -EREMOTEIO);
	EQ(raw(1), -EREMOTEIO);
	EQ(prox(), -EREMOTEIO);
	sim.fail_reg = 0x15;	/* CH0 high */
	EQ(lux(), -EREMOTEIO);
	sim.fail_reg = 0x19;	/* proximity high */
	EQ(prox(), -EREMOTEIO);
	sim.fail_reg = -1;
	assert(lux() > 0);
	EQ(prox(), 300);
	stop();
}
static void test_dark(void)
{
	sim_reset();
	start();
	assert(lux() > 0);
	sim.ch0 = sim.ch1 = 0;
	msleep(100);
	EQ(lux(), 0);
	EQ(raw(0), 0);
	stop();
}
/* Mainline's formula before the change, for one positive row. */
static u32 old_row(const struct tsl2772_lux *p, u16 ch0, u16 ch1, int scale, int trim)
{
	int lux = ((ch0 * p->ch0) - (ch1 * p->ch1)) / scale;

	return (lux * trim) / 1000;
}
static void test_calc(void)
{
	static const struct tsl2772_lux rows[] = { { 2143409, 4094339 }, { 458689, 824355 }, { } };
	const struct tsl2772_lux *t = apds9900_lux_table;
	const u32 scale = 48960 * 8;
	int done = 0;

	EQ(tsl2772_calc_lux(rows, 1000, 300, scale, 1000), 2336);
	EQ(tsl2772_calc_lux(rows, 0, 0, scale, 1000), 0);
	EQ(tsl2772_calc_lux(rows, 100, 200, scale, 1000), 0);
	EQ(tsl2772_calc_lux(rows, 5000, 0, 48960, 1000), 65535);
	EQ(tsl2772_calc_lux(rows, 65535, 0, 2720, 4000), 65535);
	EQ(tsl2772_calc_lux(rows, 0, 65535, 2720, 4000), 0);
	EQ(tsl2772_calc_lux(rows, 1000, 300, scale, 500), 1168);
	EQ(tsl2772_calc_lux(rows, 1000, 300, scale, 4000), 9344);

	srand(1);
	while (done < 1000) {
		u16 ch0 = rand() % 8000, ch1 = rand() % 4000;
		int sc = 2720 * (1 + rand() % 40) * tsl2772_als_gain[rand() % 4];
		int trim = 250 + rand() % 3751;
		u32 a, b;

		if ((s64)ch0 * t[0].ch0 < (s64)ch1 * t[0].ch1 ||
		    (s64)ch0 * t[1].ch0 < (s64)ch1 * t[1].ch1)
			continue;
		if (((s64)ch0 * t[0].ch0) / sc * trim > INT_MAX)
			continue;
		a = old_row(&t[0], ch0, ch1, sc, trim);
		b = old_row(&t[1], ch0, ch1, sc, trim);
		if (a > 65535 || b > 65535)
			continue;
		EQ(tsl2772_calc_lux(t, ch0, ch1, sc, trim), max(a, b));
		done++;
	}
}
static int probe_rows(int n, const u32 *v)
{
	sim_reset();
	props[0].name = "amstaos,lux-coefficients";
	props[0].n = n;
	memcpy(props[0].v, v, n * sizeof(*v));
	return probe();
}
static void test_coef(void)
{
	static const u32 good[] = { N9_ROWS };
	static const u32 zero[] = { 2143409, 4094339, 0, 824355 };
	u32 many[12];
	char buf[PAGE_SIZE];

	for (unsigned int i = 0; i < ARRAY_SIZE(many); i++)
		many[i] = 1000 + i;
	EQ(probe_rows(3, good), -EINVAL);
	EQ(sim.powered, 0);
	EQ(probe_rows(0, good), -EINVAL);
	EQ(probe_rows(4, zero), -EINVAL);
	EQ(probe_rows(12, many), -EINVAL);
	EQ(sim.powered, 0);

	EQ(probe_rows(10, many), 0);
	in_illuminance0_lux_table_show(&iio->dev, NULL, buf);
	EQ(strcmp(buf, "1000,1001,1002,1003,1004,1005,1006,1007,1008,1009,0,0\n"), 0);
	stop();

	EQ(probe_rows(4, good), 0);
	EQ(((struct tsl2772_chip *)iio_priv(iio))->board_lux, true);
	in_illuminance0_lux_table_show(&iio->dev, NULL, buf);
	EQ(strcmp(buf, "2143409,4094339,458689,824355,0,0\n"), 0);
	stop();

	sim_reset();
	start();
	EQ(((struct tsl2772_chip *)iio_priv(iio))->board_lux, false);
	in_illuminance0_lux_table_show(&iio->dev, NULL, buf);
	EQ(strcmp(buf, "52000,115960,36400,73840,0,0\n"), 0);
	stop();
}

static struct tsl2772_chip *chip(void) { return iio_priv(iio); }
static int within(int got, double want, double tolerance)
{
	return got >= want * (1 - tolerance) - 1 && got <= want * (1 + tolerance) + 1;
}
static void test_wait(void)
{
	s64 t;

	for (int sticky = 0; sticky < 2; sticky++) {
		sim_reset();
		sim.sticky_valid = sticky;
		EQ(probe(), 0);
		assert(within(lux(), 1757, 0.01));	/* straight after the start */
		EQ(prox(), 300);
		EQ(errors_logged, 0);

		/* Other light, then a restart: never the old count */
		sim.ch0 = 200;
		sim.ch1 = 60;
		sim.prox = 77;
		EQ(iio->info->write_raw(iio, chan(IIO_INTENSITY, 0), 0, 48960,
					IIO_CHAN_INFO_INT_TIME), 0);
		assert(within(lux(), 3460, 0.01));
		EQ(iio->info->write_raw(iio, chan(IIO_INTENSITY, 0), 1000, 0,
					IIO_CHAN_INFO_CALIBBIAS), 0);
		sim.prox = 88;
		EQ(prox(), 88);

		sim.sticky_valid = false;
		sim.stuck = true;
		EQ(iio->info->write_raw(iio, chan(IIO_INTENSITY, 0), 1000, 0,
					IIO_CHAN_INFO_CALIBBIAS), 0);
		t = now_us;
		EQ(lux(), -ETIMEDOUT);
		assert(now_us - t >= 48960 && now_us - t <= 48960 + 70000);
		EQ(prox(), -ETIMEDOUT);
		sim.stuck = false;
		stop();
	}
}
static void next(int ch0, int gain, int want, bool valid)
{
	int got = gain;
	bool ok = tsl2772_next_gain(ch0, 13824, &got);

	if (got == want && ok == valid)
		return;
	fprintf(stderr, "next_gain(%d, %d): %d %d, want %d %d\n", ch0, gain, got, ok, want, valid);
	exit(1);
}
static void test_gain(void)
{
	next(13824, 3, 1, false);
	next(13824, 2, 0, false);
	next(13824, 1, 0, false);
	next(13824, 0, 0, true);
	next(9300, 2, 1, true);
	next(9300, 0, 0, true);
	next(5000, 2, 2, true);
	next(99, 1, 2, true);
	next(24, 0, 2, false);
	next(24, 1, 3, false);
	next(24, 2, 3, false);
	next(24, 3, 3, true);
	next(0, 3, 3, true);
}
/* Light in lux behind the N9's glass, with a third as much infrared. */
static double light(double lx)
{
	sim.ch0 = lx / (2143.409 - 0.3 * 4094.339);
	sim.ch1 = 0.3 * sim.ch0;
	return lx;
}
static int set_gain(int gain)
{
	return iio->info->write_raw(iio, chan(IIO_INTENSITY, 0), gain, 0,
				    IIO_CHAN_INFO_CALIBSCALE);
}
static int event(enum iio_chan_type type, bool on)
{
	return iio->info->write_event_config(iio, chan(type, 0), IIO_EV_TYPE_THRESH,
					     IIO_EV_DIR_EITHER, on);
}
static void test_auto(void)
{
	static const double levels[] = { 5, 60000, 1, 300, 20000, 0, 50, 3000, 10, 40000, 40000 };
	s64 t;
	int starts;

	for (int sticky = 0; sticky < 2; sticky++) {
		sim_reset();
		sim.sticky_valid = sticky;
		n9();
		light(300);
		EQ(probe(), 0);
		EQ(chip()->settings.als_time, 238);
		EQ(rd(IIO_INTENSITY, 0, IIO_CHAN_INFO_CALIBSCALE), 8);
		for (unsigned int i = 0; i < ARRAY_SIZE(levels); i++) {
			double want = light(levels[i]);
			int got;

			msleep(100);	/* a measurement at the old gain */
			t = now_us;
			got = lux();
			if (!within(got, want, 0.05)) {
				fprintf(stderr, "auto: %d lux, want %.0f\n", got, want);
				exit(1);
			}
			assert(now_us - t < 500000);
			assert(within(lux(), want, 0.05));
		}
		starts = sim.chip_starts;
		for (int i = 0; i < 20; i++)
			assert(within(lux(), 40000, 0.05));
		EQ(sim.chip_starts, starts);	/* steady light, steady gain */
		EQ(errors_logged, 0);

		/* A gain set by hand stays */
		EQ(set_gain(120), 0);
		EQ(lux(), 65535);
		EQ(rd(IIO_INTENSITY, 0, IIO_CHAN_INFO_CALIBSCALE), 120);
		stop();
	}

	/* No gain change under an armed light event */
	sim_reset();
	n9();
	light(5);
	start();
	EQ(event(IIO_INTENSITY, true), 0);
	starts = sim.chip_starts;
	light(60000);
	msleep(100);
	EQ(lux(), 65535);
	EQ(rd(IIO_INTENSITY, 0, IIO_CHAN_INFO_CALIBSCALE), 8);
	EQ(sim.chip_starts, starts);
	EQ(event(IIO_INTENSITY, false), 0);
	assert(within(lux(), 60000, 0.05));

	/* A failed restart is an error, not a value */
	light(1);
	msleep(100);
	sim.fail_reg = 0x0f;
	EQ(lux(), -EREMOTEIO);
	sim.fail_reg = -1;
	stop();

	/* A chip that stops measuring */
	sim_reset();
	n9();
	light(0);
	start();
	sim.stuck = true;
	light(60000);
	EQ(set_gain(8), 0);
	EQ(lux(), -ETIMEDOUT);
	stop();

	/* Boards without coefficients keep a fixed gain and 2.72 ms */
	sim_reset();
	start();
	EQ(chip()->settings.als_time, 255);
	lux();
	starts = sim.chip_starts;
	sim.ch0 = 1;
	msleep(100);
	lux();
	EQ(rd(IIO_INTENSITY, 0, IIO_CHAN_INFO_CALIBSCALE), 1);
	EQ(sim.chip_starts, starts);
	stop();
}

static void idle(void) { msleep(100); msleep(3000); msleep(10); }
static int set_thresh(int val)
{
	return iio->info->write_event_value(iio, chan(IIO_INTENSITY, 0), IIO_EV_TYPE_THRESH,
					    IIO_EV_DIR_RISING, IIO_EV_INFO_VALUE, val, 0);
}
static void test_pm(void)
{
	int starts;

	/* Idle: off. A read gets the new light, not the count from before. */
	sim_reset();
	sim.sticky_valid = true;
	n9();
	light(300);
	start();
	assert(within(lux(), 300, 0.05));
	EQ(irq_depth, 0);
	starts = sim.chip_starts;
	msleep(1000);
	lux();
	msleep(1000);
	assert(within(lux(), 300, 0.05));
	EQ(sim.chip_starts, starts);	/* stays on between reads 1 s apart */
	idle();
	EQ(sim.powered, 0);
	EQ(irq_depth, 1);
	light(900);
	sim.prox = 555;
	assert(within(lux(), 900, 0.05));
	EQ(irq_depth, 0);
	EQ(prox(), 555);
	idle();
	EQ(sim.powered, 0);
	sim.prox = 444;
	EQ(prox(), 444);
	idle();

	/* Settings do not wake the chip, but apply when it wakes. */
	starts = pm.resumes;
	EQ(set_gain(16), 0);
	EQ(set_thresh(0x1234), 0);
	EQ(sim.powered, 0);
	EQ(pm.resumes, starts);
	assert(within(lux(), 900, 0.05));
	EQ(sim.regs[0x0f] & 3, 2);
	EQ(sim.regs[0x06], 0x34);
	EQ(sim.regs[0x07], 0x12);

	/* An enabled event keeps it on, once. */
	for (int type = IIO_INTENSITY; type <= IIO_PROXIMITY; type++) {
		idle();
		EQ(event(type, true), 0);
		EQ(event(type, true), 0);
		EQ(pm.usage, 1);
		idle();
		idle();
		EQ(sim.powered, 1);
		EQ(irq_depth, 0);
		assert(sim.regs[0] & (type == IIO_INTENSITY ? 0x10 : 0x20));
		EQ(irq_fn(1, irq_data), IRQ_HANDLED);
		EQ(event(type, false), 0);
		EQ(pm.usage, 0);
		EQ(event(type, false), 0);
		EQ(pm.usage, 0);
		EQ(sim.regs[0] & 0x30, 0);
		idle();
		EQ(sim.powered, 0);
	}

	/* Calibration wakes it. */
	EQ(in_illuminance0_target_input_store(&iio->dev, NULL, "900", 3), 3);
	EQ(sim.powered, 0);
	EQ(in_illuminance0_calibrate_store(&iio->dev, NULL, "1", 1), 1);
	idle();
	EQ(in_proximity0_calibrate_store(&iio->dev, NULL, "1", 1), 1);
	idle();
	EQ(sim.powered, 0);
	EQ(pm.usage, 0);

	/* System sleep: idle, just read, and with an event */
	EQ(the_driver->driver.pm->suspend(&client.dev), 0);
	EQ(the_driver->driver.pm->resume(&client.dev), 0);
	EQ(sim.powered, 0);
	assert(lux() > 0);
	EQ(the_driver->driver.pm->suspend(&client.dev), 0);
	EQ(sim.powered, 0);
	EQ(the_driver->driver.pm->resume(&client.dev), 0);
	assert(lux() > 0);
	EQ(event(IIO_PROXIMITY, true), 0);
	EQ(the_driver->driver.pm->suspend(&client.dev), 0);
	EQ(sim.powered, 0);
	EQ(the_driver->driver.pm->resume(&client.dev), 0);
	EQ(sim.powered, 1);
	EQ(irq_depth, 0);
	assert(sim.regs[0] & 0x20);

	/* Unbinding with armed events must not leave references behind. */
	EQ(event(IIO_INTENSITY, true), 0);
	EQ(pm.usage, 2);
	stop();
}
static void test_pmfail(void)
{
	static const int regs[] = { 0x00, 0x01, 0x0f };

	sim_reset();
	n9();
	light(300);
	start();
	idle();
	sim.fail_enable = -EIO;
	EQ(lux(), -EIO);
	EQ(raw(1), -EIO);
	EQ(prox(), -EIO);
	EQ(event(IIO_PROXIMITY, true), -EIO);
	EQ(in_illuminance0_calibrate_store(&iio->dev, NULL, "1", 1), -EIO);
	EQ(in_proximity0_calibrate_store(&iio->dev, NULL, "1", 1), -EIO);
	EQ(sim.powered, 0);
	EQ(pm.usage, 0);
	sim.fail_enable = 0;
	EQ(event(IIO_PROXIMITY, false), 0);
	EQ(pm.usage, 0);
	for (unsigned int i = 0; i < ARRAY_SIZE(regs); i++) {
		sim.fail_reg = regs[i];
		EQ(lux(), -EREMOTEIO);
		EQ(sim.powered, 0);
		EQ(pm.usage, 0);
		EQ(irq_depth, 1);
		sim.fail_reg = -1;
		assert(within(lux(), 300, 0.05));
		EQ(irq_depth, 0);
		idle();
	}

	/* A failed gain change must not leave the chip off for good. */
	assert(within(lux(), 300, 0.05));
	light(60000);
	msleep(100);
	sim.fail_reg = 0x0f;
	EQ(lux(), -EREMOTEIO);
	sim.fail_reg = -1;
	assert(within(lux(), 60000, 0.05));

	/* Switching an event on or off fails: state and reference agree. */
	sim.fail_reg = 0x0f;
	EQ(event(IIO_PROXIMITY, true), -EREMOTEIO);
	EQ(pm.usage, 0);
	EQ(iio->info->read_event_config(iio, chan(IIO_PROXIMITY, 0), 0, 0), 0);
	sim.fail_reg = -1;
	EQ(event(IIO_PROXIMITY, true), 0);
	EQ(pm.usage, 1);
	stop();

	/* The supplies go off even if the chip does not answer. */
	sim_reset();
	start();
	assert(lux() > 0);
	sim.fail_reg = 0;
	idle();
	EQ(sim.powered, 0);
	sim.fail_reg = -1;
	assert(lux() > 0);
	stop();

	/* Probe fails at the end or in the middle. */
	sim_reset();
	sim.fail_register = -ENOMEM;
	EQ(probe(), -ENOMEM);
	EQ(sim.powered, 0);
	EQ(pm.enabled, false);
	EQ(pm.usage, 0);
	sim_reset();
	sim.fail_reg = 0x0f;
	EQ(probe(), -EREMOTEIO);
	EQ(sim.powered, 0);
	EQ(sim.offline_access, 0);

	/* Without an interrupt */
	sim_reset();
	client.irq = 0;
	irq_depth = 0;
	start();
	idle();
	assert(lux() > 0);
	EQ(irq_depth, 0);
	stop();
}

int main(int argc, char **argv)
{
	static const struct { const char *name; void (*fn)(void); } tests[] = {
		{ "errors", test_errors },
		{ "dark", test_dark },
		{ "calc", test_calc },
		{ "coef", test_coef },
		{ "wait", test_wait },
		{ "gain", test_gain },
		{ "auto", test_auto },
		{ "pm", test_pm },
		{ "pmfail", test_pmfail },
	};

	verbose = getenv("VERBOSE");
	for (int i = 1; i < argc; i++) {
		unsigned int t;

		for (t = 0; t < ARRAY_SIZE(tests); t++)
			if (!strcmp(tests[t].name, argv[i]))
				break;
		assert(t < ARRAY_SIZE(tests));
		tests[t].fn();
		printf("%s: pass\n", argv[i]);
	}
	return 0;
}
