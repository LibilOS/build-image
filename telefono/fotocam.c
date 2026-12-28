// Prueba de captura de LibilOS: enlaza sensor -> csiphy -> csid -> vfe, toma unos cuadros y mide el último.
// Uso: fotocam SENSOR CSIPHY [salida.bmp] [ganancia] [ancho alto]   Con CRUDO=archivo guarda el cuadro sin procesar; EXPO=líneas fija la exposición.
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>
#include <linux/media.h>
#include <linux/v4l2-subdev.h>
#include <linux/videodev2.h>
#define N 4
#define CUADROS 12
static struct media_v2_topology t;
static struct media_v2_entity *en;
static struct media_v2_interface *in;
static struct media_v2_pad *pa;
static struct media_v2_link *li;
static int mfd = -1;
static void muere(const char *q) { fprintf(stderr, "FALLO %s: %s\n", q, strerror(errno)); exit(1); }
static int pide(int fd, unsigned long c, void *a) { int r; do r = ioctl(fd, c, a); while (r < 0 && errno == EINTR); return r; }
static struct media_v2_entity *busca(const char *n) {
	for (unsigned i = 0; i < t.num_entities; i++) if (!strncmp(en[i].name, n, strlen(n))) return &en[i];
	fprintf(stderr, "FALLO no existe %s\n", n); exit(1);
}
static int abre(struct media_v2_entity *e) {
	for (unsigned i = 0; i < t.num_links; i++) {
		if ((li[i].flags & MEDIA_LNK_FL_LINK_TYPE) != MEDIA_LNK_FL_INTERFACE_LINK || li[i].sink_id != e->id) continue;
		for (unsigned j = 0; j < t.num_interfaces; j++) if (in[j].id == li[i].source_id) {
			char r[64], d[256], *b; ssize_t l;
			snprintf(r, sizeof r, "/sys/dev/char/%u:%u", in[j].devnode.major, in[j].devnode.minor);
			if ((l = readlink(r, d, sizeof d - 1)) < 0) muere(r);
			d[l] = 0; b = strrchr(d, '/'); snprintf(r, sizeof r, "/dev/%s", b + 1);
			int fd = open(r, O_RDWR); if (fd < 0) muere(r);
			printf("%-20s %s\n", e->name, r); return fd;
		}
	}
	fprintf(stderr, "FALLO %s sin nodo\n", e->name); exit(1);
}
static void enlaza(struct media_v2_entity *a, int pad, struct media_v2_entity *b) {
	struct media_link_desc l = { .source = { .entity = a->id, .index = pad, .flags = MEDIA_PAD_FL_SOURCE },
		.sink = { .entity = b->id, .index = 0, .flags = MEDIA_PAD_FL_SINK }, .flags = MEDIA_LNK_FL_ENABLED };
	if (pide(mfd, MEDIA_IOC_SETUP_LINK, &l)) muere(b->name);
}
static void formato(int fd, int pad, struct v4l2_mbus_framefmt *f, const char *n) {
	struct v4l2_subdev_format s = { .which = V4L2_SUBDEV_FORMAT_ACTIVE, .pad = pad, .format = *f };
	if (pide(fd, VIDIOC_SUBDEV_S_FMT, &s)) muere(n);
	if (s.format.code != f->code || s.format.width != f->width || s.format.height != f->height) {
		fprintf(stderr, "FALLO %s cambia el formato a %x %ux%u\n", n, s.format.code, s.format.width, s.format.height); exit(1);
	}
}
int main(int c, char **v) {
	if (c < 3) { fprintf(stderr, "Uso: %s SENSOR CSIPHY [salida.bmp] [ganancia] [ancho alto]\n", v[0]); return 2; }
	setvbuf(stdout, NULL, _IOLBF, 0);
	glob_t g; struct media_device_info mi;
	if (!glob("/dev/media*", 0, NULL, &g)) for (size_t i = 0; i < g.gl_pathc; i++) {
		int fd = open(g.gl_pathv[i], O_RDWR);
		if (fd >= 0 && !pide(fd, MEDIA_IOC_DEVICE_INFO, &mi) && !strcmp(mi.driver, "qcom-camss")) { mfd = fd; break; }
		if (fd >= 0) close(fd);
	}
	if (mfd < 0) { fprintf(stderr, "FALLO no hay dispositivo de captura\n"); return 1; }
	if (pide(mfd, MEDIA_IOC_G_TOPOLOGY, &t)) muere("topología");
	en = calloc(t.num_entities, sizeof *en); in = calloc(t.num_interfaces, sizeof *in);
	pa = calloc(t.num_pads, sizeof *pa); li = calloc(t.num_links, sizeof *li);
	t.ptr_entities = (uintptr_t)en; t.ptr_interfaces = (uintptr_t)in; t.ptr_pads = (uintptr_t)pa; t.ptr_links = (uintptr_t)li;
	if (pide(mfd, MEDIA_IOC_G_TOPOLOGY, &t)) muere("topología");
	for (unsigned i = 0; i < t.num_entities; i++) for (unsigned j = 0; j < t.num_links; j++) {
		// Suelta los enlaces que hayan quedado puestos de otra prueba
		(void)i; if ((li[j].flags & (MEDIA_LNK_FL_ENABLED | MEDIA_LNK_FL_IMMUTABLE | MEDIA_LNK_FL_LINK_TYPE)) != MEDIA_LNK_FL_ENABLED) continue;
		struct media_link_desc l = { 0 };
		for (unsigned k = 0; k < t.num_pads; k++) {
			if (pa[k].id == li[j].source_id) { l.source.entity = pa[k].entity_id; l.source.index = pa[k].index; }
			if (pa[k].id == li[j].sink_id) { l.sink.entity = pa[k].entity_id; l.sink.index = pa[k].index; }
		}
		pide(mfd, MEDIA_IOC_SETUP_LINK, &l); li[j].flags &= ~MEDIA_LNK_FL_ENABLED;
	}
	struct media_v2_entity *es = busca(v[1]), *ep = busca(v[2]), *ec = busca("msm_csid0"), *ev = busca("msm_vfe0_rdi0"), *ed = busca("msm_vfe0_video0");
	enlaza(ep, 1, ec); enlaza(ec, 1, ev);
	int fs = abre(es), fp = abre(ep), fc = abre(ec), fv = abre(ev), fd = abre(ed);
	struct v4l2_subdev_format sf = { .which = V4L2_SUBDEV_FORMAT_ACTIVE };
	if (pide(fs, VIDIOC_SUBDEV_G_FMT, &sf)) muere("formato del sensor");
	if (c > 6) { sf.format.width = atoi(v[5]); sf.format.height = atoi(v[6]); if (pide(fs, VIDIOC_SUBDEV_S_FMT, &sf)) muere("tamaño del sensor"); }
	struct v4l2_mbus_framefmt *f = &sf.format; f->field = V4L2_FIELD_NONE;
	uint32_t W = f->width, H = f->height, px = 0; int rx, ry; // rx, ry: dónde cae el rojo
	switch (f->code) {
	case MEDIA_BUS_FMT_SBGGR10_1X10: px = V4L2_PIX_FMT_SBGGR10P; rx = 1; ry = 1; break;
	case MEDIA_BUS_FMT_SGBRG10_1X10: px = V4L2_PIX_FMT_SGBRG10P; rx = 0; ry = 1; break;
	case MEDIA_BUS_FMT_SGRBG10_1X10: px = V4L2_PIX_FMT_SGRBG10P; rx = 1; ry = 0; break;
	case MEDIA_BUS_FMT_SRGGB10_1X10: px = V4L2_PIX_FMT_SRGGB10P; rx = 0; ry = 0; break;
	default: fprintf(stderr, "FALLO formato %x\n", f->code); return 1;
	}
	printf("sensor %ux%u %x\n", W, H, f->code);
	if (c > 4) { struct v4l2_control k = { V4L2_CID_ANALOGUE_GAIN, atoi(v[4]) }; if (pide(fs, VIDIOC_S_CTRL, &k)) perror("ganancia"); }
	if (getenv("EXPO")) { struct v4l2_control k = { V4L2_CID_EXPOSURE, atoi(getenv("EXPO")) }; if (pide(fs, VIDIOC_S_CTRL, &k)) perror("exposición"); }
	int64_t pr = 0; struct v4l2_ext_control xe = { .id = V4L2_CID_PIXEL_RATE }; struct v4l2_ext_controls xs = { .count = 1, .controls = &xe }; if (!pide(fs, VIDIOC_G_EXT_CTRLS, &xs)) pr = xe.value64;
	struct v4l2_control ke = { V4L2_CID_EXPOSURE, 0 }, kg = { V4L2_CID_ANALOGUE_GAIN, 0 }, kh = { V4L2_CID_HBLANK, 0 }; pide(fs, VIDIOC_G_CTRL, &ke); pide(fs, VIDIOC_G_CTRL, &kg); pide(fs, VIDIOC_G_CTRL, &kh);
	if (pr > 0) printf("puesto %d lineas de %.3f us, ganancia %d\n", ke.value, (W + kh.value) * 1e6 / pr, kg.value);
	formato(fp, 0, f, "csiphy"); formato(fc, 0, f, "csid"); formato(fv, 0, f, "vfe");
	struct v4l2_format vf = { .type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE };
	vf.fmt.pix_mp.width = W; vf.fmt.pix_mp.height = H; vf.fmt.pix_mp.pixelformat = px; vf.fmt.pix_mp.field = V4L2_FIELD_NONE; vf.fmt.pix_mp.num_planes = 1;
	if (pide(fd, VIDIOC_S_FMT, &vf)) muere("formato de video");
	uint32_t paso = vf.fmt.pix_mp.plane_fmt[0].bytesperline;
	if (vf.fmt.pix_mp.pixelformat != px || vf.fmt.pix_mp.width != W || vf.fmt.pix_mp.height != H || paso < W * 5 / 4) { fprintf(stderr, "FALLO video no acepta el formato\n"); return 1; }
	struct v4l2_requestbuffers rb = { .count = N, .type = vf.type, .memory = V4L2_MEMORY_MMAP };
	if (pide(fd, VIDIOC_REQBUFS, &rb) || rb.count < 2) muere("memoria");
	uint8_t *m[32]; size_t tam = 0; if (rb.count > 32) rb.count = 32;
	for (unsigned i = 0; i < rb.count; i++) {
		struct v4l2_plane pl = { 0 }; struct v4l2_buffer b = { .index = i, .type = vf.type, .memory = V4L2_MEMORY_MMAP, .m.planes = &pl, .length = 1 };
		if (pide(fd, VIDIOC_QUERYBUF, &b)) muere("memoria");
		tam = pl.length; m[i] = mmap(NULL, tam, PROT_READ | PROT_WRITE, MAP_SHARED, fd, pl.m.mem_offset);
		if (m[i] == MAP_FAILED) muere("mmap");
		memset(m[i], 0, tam); if (pide(fd, VIDIOC_QBUF, &b)) muere("cola");
	}
	if (tam < (size_t)paso * H) { fprintf(stderr, "FALLO memoria corta\n"); return 1; }
	int ty = vf.type; if (pide(fd, VIDIOC_STREAMON, &ty)) muere("arrancar la captura");
	int ult = -1, ok = 0; uint64_t t0 = 0, t1 = 0;
	for (int i = 0; i < CUADROS; i++) {
		struct pollfd p = { fd, POLLIN, 0 };
		if (poll(&p, 1, 3000) <= 0) { fprintf(stderr, "FALLO sin imagen en 3 s (llegaron %d)\n", ok); break; }
		struct v4l2_plane pl = { 0 }; struct v4l2_buffer b = { .type = vf.type, .memory = V4L2_MEMORY_MMAP, .m.planes = &pl, .length = 1 };
		if (pide(fd, VIDIOC_DQBUF, &b)) { perror("FALLO sacar cuadro"); break; }
		t1 = b.timestamp.tv_sec * 1000000ull + b.timestamp.tv_usec; if (!ok) t0 = t1;
		if (b.flags & V4L2_BUF_FLAG_ERROR) printf("cuadro %u con error\n", b.sequence);
		ok++; ult = b.index;
		if (i < CUADROS - 1 && pide(fd, VIDIOC_QBUF, &b)) { perror("FALLO cola"); break; }
	}
	uint8_t *cp = NULL; if (ult >= 0 && (cp = malloc(tam))) memcpy(cp, m[ult], tam);
	if (pide(fd, VIDIOC_STREAMOFF, &ty)) perror("FALLO parar");
	printf("cuadros %d de %d", ok, CUADROS); if (ok > 1 && t1 > t0) printf(", %.1f por segundo", (ok - 1) * 1e6 / (t1 - t0)); puts("");
	if (!cp) return 1;
	if (getenv("CRUDO")) { FILE *o = fopen(getenv("CRUDO"), "wb"); if (!o) muere("crudo"); fprintf(o, "%u %u %u %d %d\n", W, H, paso, rx, ry); fwrite(cp, 1, (size_t)paso * H, o); fclose(o); }
#define P(x, y) (cp[(size_t)(y) * paso + (x) / 4 * 5 + (x) % 4])
	uint32_t h[256] = { 0 }; uint64_t s = 0, n = 0, dif = 0;
	for (uint32_t y = 0; y < H; y++) for (uint32_t x = 0; x < W; x++) { uint8_t q = P(x, y); h[q]++; s += q; n++; if (x > 1) dif += abs(q - P(x - 2, y)); }
	uint32_t lo = 0, hi = 255; uint64_t a = 0; while (lo < 255 && (a += h[lo]) < n / 200) lo++; a = 0; while (hi > lo + 1 && (a += h[hi]) < n / 200) hi--;
	int niv = 0; for (int i = 0; i < 256; i++) niv += h[i] > 0;
	printf("brillo medio %.1f, rango %u-%u, niveles %d, cambio entre vecinos %.2f, ceros %.1f %%\n", (double)s / n, lo, hi, niv, (double)dif / n, 100.0 * h[0] / n);
	if (c > 3 && *v[3]) {
		// Media resolución: cada grupo de 2x2 da un punto en color
		uint32_t w = W / 2, al = H / 2, fila = (w * 3 + 3) & ~3u, total = 54 + fila * al; uint8_t *o = calloc(1, total); if (!o) return 1;
		double sc[3] = { 0 }; for (uint32_t y = 0; y < al; y++) for (uint32_t x = 0; x < w; x++) {
			sc[0] += P(2 * x + 1 - rx, 2 * y + 1 - ry); sc[1] += (P(2 * x + rx, 2 * y + 1 - ry) + P(2 * x + 1 - rx, 2 * y + ry)) / 2.; sc[2] += P(2 * x + rx, 2 * y + ry); }
		double neg = lo * (double)w * al, gan[3]; for (int k = 0; k < 3; k++) { gan[k] = sc[k] - neg > 1 ? (sc[1] - neg) / (sc[k] - neg) : 1; if (gan[k] > 4 || gan[k] < .25) gan[k] = 1; }
		o[0] = 'B'; o[1] = 'M'; memcpy(o + 2, &total, 4); o[10] = 54; o[14] = 40; memcpy(o + 18, &w, 4); memcpy(o + 22, &al, 4); o[26] = 1; o[28] = 24;
		for (uint32_t y = 0; y < al; y++) for (uint32_t x = 0; x < w; x++) {
			double q[3] = { P(2 * x + 1 - rx, 2 * y + 1 - ry), (P(2 * x + rx, 2 * y + 1 - ry) + P(2 * x + 1 - rx, 2 * y + ry)) / 2., P(2 * x + rx, 2 * y + ry) };
			for (int k = 0; k < 3; k++) { double z = (q[k] - lo) / (hi - lo) * gan[k]; z = z < 0 ? 0 : z > 1 ? 1 : z; z = z * (2 - z); o[54 + (al - 1 - y) * fila + x * 3 + k] = z * 255; }
		}
		int sa = open(v[3], O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW, 0600); if (sa < 0 || write(sa, o, total) != (ssize_t)total) muere("guardar"); close(sa);
	}
	return ok == CUADROS && niv > 8 ? 0 : 1;
}
