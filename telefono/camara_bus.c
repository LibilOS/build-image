// SPDX-License-Identifier: GPL-2.0
/*
 * Solo para la prueba de cámara: añade en memoria las rutas de bus que la descripción instalada aún no trae.
 * Son las mismas que lleva sc7180.dtsi en la rama libilos/camara. No se puede descargar; reiniciar lo quita.
 */
#include <linux/module.h>
#include <linux/of.h>
#include <dt-bindings/interconnect/qcom,sc7180.h>

static struct of_changeset cs;

static u32 ph(const char *compatible)
{
	struct device_node *np = of_find_compatible_node(NULL, NULL, compatible), *i;
	u32 r;

	if (!np)
		return 0;
	if (!np->phandle) {
		/* Nadie lo referencia y por eso no tiene número: le doy uno libre */
		for (r = 0x10000; (i = of_find_node_by_phandle(r)); r++)
			of_node_put(i);
		np->phandle = r;
	}
	r = np->phandle;
	of_node_put(np);
	return r;
}

static int __init camara_bus_init(void)
{
	static const char * const n[] = { "cam_ahb", "cam_hf_0_camnoc", "cam_hf_0_mnoc", "cam_hf_1_mnoc" };
	u32 gem = ph("qcom,sc7180-gem-noc"), cfg = ph("qcom,sc7180-config-noc"), cam = ph("qcom,sc7180-camnoc-virt");
	u32 mm = ph("qcom,sc7180-mmss-noc"), mc = ph("qcom,sc7180-mc-virt");
	u32 r[] = {
		gem, MASTER_APPSS_PROC, 0, cfg, SLAVE_CAMERA_CFG, 0,
		cam, MASTER_CAMNOC_HF0_UNCOMP, 0, cam, SLAVE_CAMNOC_UNCOMP, 0,
		mm, MASTER_CAMNOC_HF0, 0, mc, SLAVE_EBI1, 0,
		mm, MASTER_CAMNOC_HF1, 0, mc, SLAVE_EBI1, 0,
	};
	struct device_node *np;
	int ret;

	if (!gem || !cfg || !cam || !mm || !mc)
		return -ENODEV;
	np = of_find_compatible_node(NULL, NULL, "qcom,sc7180-camss");
	if (!np)
		return -ENODEV;
	if (of_property_present(np, "interconnects")) {
		of_node_put(np);
		return 0;
	}
	of_changeset_init(&cs);
	ret = of_changeset_add_prop_u32_array(&cs, np, "interconnects", r, ARRAY_SIZE(r));
	if (!ret)
		ret = of_changeset_add_prop_string_array(&cs, np, "interconnect-names", n, ARRAY_SIZE(n));
	if (!ret)
		ret = of_changeset_apply(&cs);
	of_node_put(np);
	if (ret)
		of_changeset_destroy(&cs);
	else
		pr_info("camara_bus: rutas de bus añadidas en memoria\n");
	return ret;
}
module_init(camara_bus_init);
MODULE_DESCRIPTION("LibilOS: rutas de bus para la prueba de cámara");
MODULE_LICENSE("GPL");
