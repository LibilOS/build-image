// SPDX-License-Identifier: GPL-2.0
/*
 * Prueba temporal del NFC del Redmi Note 9 Pro (joyeuse). No queda cargado: init siempre devuelve un error.
 * paso=1 solo lee las patillas 12 y 34 a 37; paso=2 enciende el chip, le habla por I2C a mano y deja todo como estaba.
 * Cableado: curtana-q-oss, atoll-idp.dtsi (nq@28): SDA 34, SCL 35, FIRM 36, IRQ 37, VEN 12.
 */
#include <linux/delay.h>
#include <linux/io.h>
#include <linux/module.h>
#include <linux/of.h>

#define SUR 0x03d00000
#define SDA 34
#define SCL 35
#define FIRM 36
#define IRQ 37
#define VEN 12
#define DIR 0x28
#define PULL_UP 3
#define OE BIT(9)

static int paso = 1;
module_param(paso, int, 0);
static const int patas[] = { VEN, SDA, SCL, FIRM, IRQ };
static void __iomem *r[5];
static u32 ctl[5], io[5];

static void __iomem *reg(int g)
{
	int i;

	for (i = 0; i < 5; i++)
		if (patas[i] == g)
			return r[i];
	return NULL;
}
static int lee(int g) { return readl(reg(g) + 4) & 1; }
static void saca(int g, int v)
{
	writel(v ? BIT(1) : 0, reg(g) + 4);
	writel(OE, reg(g));
}
/* Drenador abierto: 1 suelta la línea, 0 la baja. */
static void linea(int g, int v)
{
	if (v) {
		writel(PULL_UP, reg(g));
	} else {
		writel(0, reg(g) + 4);
		writel(PULL_UP | OE, reg(g));
	}
	readl(reg(g));
	udelay(6);
}
static int sube_scl(void)
{
	int i;

	linea(SCL, 1);
	for (i = 0; i < 200; i++) {
		if (lee(SCL))
			return 0;
		udelay(10);
	}
	return -ETIMEDOUT;
}
static void empieza(void) { linea(SDA, 1); sube_scl(); linea(SDA, 0); linea(SCL, 0); }
static void termina(void) { linea(SDA, 0); sube_scl(); linea(SDA, 1); }
static int bit(int v)
{
	int b;

	linea(SDA, v);
	if (sube_scl())
		return -ETIMEDOUT;
	b = lee(SDA);
	linea(SCL, 0);
	return b;
}
/* 0 si el chip contesta. */
static int manda(u8 b)
{
	int i;

	for (i = 7; i >= 0; i--)
		if (bit(b >> i & 1) < 0)
			return -ETIMEDOUT;
	return bit(1);
}
static int escribe(const u8 *b, int n)
{
	int i, e;

	empieza();
	e = manda(DIR << 1);
	for (i = 0; !e && i < n; i++)
		e = manda(b[i]);
	termina();
	return e;
}
static int recibe(u8 *b, int n)
{
	int i, k, e;

	empieza();
	e = manda(DIR << 1 | 1);
	for (i = 0; !e && i < n; i++) {
		b[i] = 0;
		for (k = 0; k < 8; k++) {
			e = bit(1);
			if (e < 0)
				break;
			b[i] = b[i] << 1 | e;
			e = 0;
		}
		if (!e)
			bit(i == n - 1);
	}
	termina();
	return e;
}
static int espera(void)
{
	int i;

	for (i = 0; i < 300; i++) {
		if (lee(IRQ))
			return 0;
		msleep(1);
	}
	return -ETIMEDOUT;
}
static int respuesta(const char *de)
{
	u8 b[3 + 255];
	int e = espera();

	if (e) {
		pr_info("nfc-prueba: %s: el chip no avisa\n", de);
		return e;
	}
	e = recibe(b, 3);
	if (!e && b[2])
		e = recibe(b + 3, b[2]);
	if (e)
		pr_info("nfc-prueba: %s: no se pudo leer (%d)\n", de, e);
	else
		pr_info("nfc-prueba: %s: %*ph\n", de, min(3 + b[2], 40), b);
	return e;
}
static void habla(void)
{
	static const u8 reinicia[] = { 0x20, 0x00, 0x01, 0x00 }, inicia1[] = { 0x20, 0x01, 0x00 }, inicia2[] = { 0x20, 0x01, 0x02, 0x00, 0x00 };
	int e, i;

	saca(FIRM, 0);
	writel(0, reg(IRQ));
	linea(SDA, 1);
	linea(SCL, 1);
	saca(VEN, 0);
	msleep(20);
	pr_info("nfc-prueba: apagado: SDA %d SCL %d IRQ %d\n", lee(SDA), lee(SCL), lee(IRQ));
	saca(VEN, 1);
	msleep(50);
	pr_info("nfc-prueba: encendido: SDA %d SCL %d IRQ %d\n", lee(SDA), lee(SCL), lee(IRQ));
	for (i = 0, e = 1; e && i < 5; i++) {
		e = escribe(reinicia, sizeof(reinicia));
		msleep(5);
	}
	pr_info("nfc-prueba: reiniciar: %s, intento %d\n", e ? "no contesta" : "CONTESTA", i);
	if (e || respuesta("reiniciar"))
		return;
	/* NCI 2 manda además un aviso con la versión y pide otra forma de iniciar. */
	msleep(20);
	i = lee(IRQ);
	if (i)
		respuesta("version");
	e = i ? escribe(inicia2, sizeof(inicia2)) : escribe(inicia1, sizeof(inicia1));
	pr_info("nfc-prueba: iniciar (NCI %d): %s\n", i ? 2 : 1, e ? "no contesta" : "contesta");
	if (!e)
		respuesta("iniciar");
}
static int __init empezar(void)
{
	int i, n = 0;

	if (!of_machine_is_compatible("xiaomi,joyeuse"))
		return -ENODEV;
	for (i = 0; i < 5; i++, n++) {
		r[i] = ioremap(SUR + 0x1000 * patas[i], 0x10);
		if (!r[i])
			goto fin;
		ctl[i] = readl(r[i]);
		io[i] = readl(r[i] + 4);
		pr_info("nfc-prueba: patilla %d: control %#x, valor %#x\n", patas[i], ctl[i], io[i]);
	}
	if (paso == 2) {
		habla();
		for (i = 0; i < 5; i++) {
			writel(io[i], r[i] + 4);
			writel(ctl[i], r[i]);
		}
	}
	pr_info("nfc-prueba: paso %d terminado\n", paso);
fin:
	while (n--)
		iounmap(r[n]);
	return -ECANCELED;
}
module_init(empezar);
MODULE_DESCRIPTION("Prueba temporal del NFC de joyeuse");
MODULE_LICENSE("GPL");
