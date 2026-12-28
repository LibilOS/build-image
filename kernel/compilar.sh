export ARCH=arm64 LLVM=1 KBUILD_BUILD_USER=libilos KBUILD_BUILD_HOST=libilos; cd ~/k73/linux; O=${KERNEL_OUT:-$HOME/k73/out}
nice make LOCALVERSION= -k -j4 O=$O Image vmlinuz.efi modules qcom/sm7125-xiaomi-joyeuse-huaxing.dtb > $O.log 2>&1; r=$?; echo "salida $r" | tee -a $O.log; date
grep -nE "error:|Error [0-9]" $O.log | head -20
exit $r
