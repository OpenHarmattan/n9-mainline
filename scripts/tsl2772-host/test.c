// SPDX-License-Identifier: GPL-2.0-only
/* Host tests for tsl2772.c, which the runner compiles into this file. */
#include "mock.h"
#include DRIVER

s64 now_us;
int errors_logged;
struct sim sim;
struct prop props[8];
static struct i2c_client client;
static const char *client_id;
static struct iio_dev *iio;
static irqreturn_t (*irq_fn)(int, void *);
static void *irq_data;
static bool verbose;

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
int devm_iio_device_register(struct device *dev, struct iio_dev *d) { return 0; }
int iio_push_event(struct iio_dev *d, u64 code, s64 ts) { return 0; }

/* ---- chip ---- */
static u16 count(double per_ms, double ms, int full)
{
	static const int gain[] = { 1, 8, 16, 120 };
	double v = per_ms * ms * gain[sim.regs[0x0f] & 3];

	return v > full ? full : v;
}
static void sim_run(void)
{
	int cycles = 256 - sim.regs[0x01];
	double ms = cycles * 2.72;
	int full = min(cycles * 1024 - 1, 65535);
	u16 v;

	if (!sim.powered || (sim.regs[0] & 7) != 7 || sim.stuck)
		return;
	/* A proximity cycle (about 3 ms) comes before the light one. */
	if (now_us - sim.started_us >= 3000) {
		sim.prx_valid = true;
		sim.regs[0x18] = sim.prox;
		sim.regs[0x19] = sim.prox >> 8;
	}
	if (now_us - sim.started_us >= 3000 + ms * 1000) {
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
	if (reg == 0 && (val & 7) != 7)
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
	assert(!sim.powered && !sim.offline_access);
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
#define EQ(a, b) do { long _a = (a), _b = (b); if (_a != _b) { \
	fprintf(stderr, "%s:%d: %s is %ld, want %ld\n", __func__, __LINE__, #a, _a, _b); \
	exit(1); } } while (0)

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
#ifdef TEST_CALC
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
#endif
#ifdef TEST_COEF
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
#endif

int main(int argc, char **argv)
{
	static const struct { const char *name; void (*fn)(void); } tests[] = {
		{ "errors", test_errors },
		{ "dark", test_dark },
#ifdef TEST_CALC
		{ "calc", test_calc },
#endif
#ifdef TEST_COEF
		{ "coef", test_coef },
#endif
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
