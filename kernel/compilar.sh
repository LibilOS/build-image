export ARCH=arm64 LLVM=1 KBUILD_BUILD_USER=libilos KBUILD_BUILD_HOST=libilos; cd ~/k73/linux
nice make LOCALVERSION= -k -j4 O=~/k73/out Image vmlinuz.efi modules qcom/sm7125-xiaomi-joyeuse-huaxing.dtb > ~/k73/build.log 2>&1; r=$?; echo "salida $r" | tee -a ~/k73/build.log; date
grep -nE "error:|Error [0-9]" ~/k73/build.log | head -20
exit $r
