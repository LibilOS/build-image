cd "$(dirname "$0")"; C=$PWD; export ARCH=arm64 LLVM=1; cd ~/k73/linux; O=${KERNEL_OUT:-$HOME/k73/out}; mkdir -p $O
cp "$C/config-7.3.11-libilos" $O/.config
./scripts/config --file $O/.config --set-str LOCALVERSION "-libilos" -d DEBUG_INFO_DWARF5 -d DEBUG_INFO_BTF -e DEBUG_INFO_NONE \
 -d DRM_PANEL_SAMSUNG_S6E3FC3 -d DRM_PANEL_TIANMA_NT36675 -m INPUT_AW8695 -m INPUT_DRV2624_HAPTICS -m BATTERY_QCOM_QG -m CHARGER_QCOM_SMB2 \
 -e DRM_PANEL_HUAXING_FT8756 -e TOUCHSCREEN_FT8756 -m SND_SOC_SM8250 -m PINCTRL_SC7180_LPASS_LPI -m PINCTRL_SM8250_LPASS_LPI -e EXT4_FS -e VFAT_FS -d WERROR -d DRM_MSM_KMS_FBDEV
./scripts/config --keep-case --file $O/.config -e FONTS -e FONT_8x8 -e FONT_8x16 -e FONT_TER16x32
make -s O=$O olddefconfig 2>&1 | tail -5
for c in QG QCOM_SMB HUAXING FT8756 AW8695 DRV2624 LPASS_LPI SND_SOC_WCD937X= LPASS_RX SM8250 ATH10K_SNOC DRM_MSM= QCOM_IPA TYPEC_QCOM SCSI_UFS_QCOM= SQUASHFS= SECURITY_APPARMOR= USER_NS= DM_VERITY= BINDER EFI_ZBOOT= LOCALVERSION= CAMSS SC_.*7180 QCOM_PD_MAPPER QCOM_Q6V5_PAS TAS2562; do grep -E "^CONFIG_[A-Z0-9_]*$c" $O/.config | tr '\n' ' '; done; echo; grep -c =m $O/.config
make -s O=$O qcom/sm7125-xiaomi-joyeuse-huaxing.dtb 2>&1 | tail -15; ls -l $O/arch/arm64/boot/dts/qcom/*joyeuse*
