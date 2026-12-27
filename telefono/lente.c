// Prueba los motores de enfoque sin encender ninguna cámara: los abre, mueve la lente y la deja en reposo.
// Uso: lente [veces]. Solo imprime números. Se compila estático con gcc.
#include <errno.h>
#include <fcntl.h>
#include <linux/videodev2.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>
int main(int c, char **v) {
	int n = 0, mal = 0, veces = c > 1 ? atoi(v[1]) : 1;
	for (int i = 0; i < 64; i++) {
		char r[96], s[64] = ""; snprintf(r, sizeof r, "/sys/class/video4linux/v4l-subdev%d/name", i);
		FILE *f = fopen(r, "r"); if (!f) continue;
		if (!fgets(s, sizeof s, f)) s[0] = 0;
		fclose(f); s[strcspn(s, "\n")] = 0; if (strncmp(s, "dw", 2)) continue;
		n++; snprintf(r, sizeof r, "/dev/v4l-subdev%d", i); int fallos = 0, e = 0;
		for (int k = 0; k < veces; k++) {
			int d = open(r, O_RDWR); if (d < 0) { e = errno; fallos++; continue; }
			for (int p = 0; p <= 400; p += 100) { struct v4l2_control x = {V4L2_CID_FOCUS_ABSOLUTE, p == 400 ? 0 : p}; if (ioctl(d, VIDIOC_S_CTRL, &x)) { e = errno; fallos++; } usleep(60000); }
			close(d); if (k + 1 < veces) sleep(2);
		}
		printf("%s: %s", s, fallos ? "FALLA" : "se mueve"); if (fallos) printf(" (%d, %s)", fallos, strerror(e)); puts(""); mal += !!fallos;
	}
	if (!n) puts("no hay motores de enfoque");
	return mal || !n;
}
