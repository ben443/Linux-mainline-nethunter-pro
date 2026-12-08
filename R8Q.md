# Samsung Galaxy S20 FE 5G (`r8q`) Mainline Kernel Guide

This repository targets mainline Linux (7.1.x) for **Kali NetHunter Pro** on Qualcomm Snapdragon 865 (`sm8250`), with focused support for the **Samsung Galaxy S20 FE 5G (`r8q`)**.

## Hardware Support Summary

| Subsystem | Component | Status / Notes |
| --- | --- | --- |
| SoC / Storage | SM8250, UFS | Working (`ufshcd.c` disables WriteBooster on `samsung,r8q`) |
| Display | SimpleDRM (`1080x2400`, `68x151 mm`) | Working; reports `DRM_MODE_CONNECTOR_DSI` so Wayland/Mutter maps touch rotation |
| GPU | Adreno A650 (`msm`) | Working; `adreno_gpu.c` auto-allocates dynamic DMA zap buffer on `samsung,r8q` (override via `msm.r8q_zap_dyn=0\|1`) |
| Touchscreen | STM `FTS5CU56A` (`0x49`) / Zinitix `ZT7650` (`0x20`) | Both supported in-tree over `i2c5` (`i2c-qcom-geni` SE-DMA mode) |
| Battery / Charger / Telemetry | Maxim `MAX77705` (PASS2), `MAX17042` fuel gauge, `max77705-hwmon` | Working (`max77705.c` accepts PASS2; `hwmon` exposes `VBYP`/`VSYS`/`IIN`/`ISYS`) |
| Wi-Fi | Qualcomm `QCA6390` (`ath11k_pci`) | Working; `pci-pwrctrl-pwrseq` & `pwrseq-qcom-wcn` built-in for boot PCIe enumeration |
| Bluetooth | Qualcomm `QCA6390` over `uart6` (`hci_qca`) | Working |
| USB | DWC3 OTG (`usb-role-switch`) + NetHunter ConfigFS gadgets | Defaults to `peripheral`; switchable to `host` at runtime for external USB Wi-Fi adapters |
| Video Codec | Qualcomm `Venus` (`qcom-venus`) | Enabled (`qcom/sm8250/Samsung/r8q/venus.mbn`) |
| Camera | Rear telephoto SK hynix `Hi-847` + `AK7375` AF (`camss`) | DT power sequencing & orientation/rotation controls supported in `hi847.c` |
| DSPs | ADSP, CDSP, SLPI (`qcom_q6v5_pas`) | Enabled as modules so firmware loads after rootfs mount |
| Crash Logs | `ramoops` / `pstore` (`0x9fa00000`) | Enabled |

## Required Firmware Files

Place the extracted device-signed firmware files in `/lib/firmware`:

- `qcom/sm8250/a650_zap.mbn` (and split `.b*` segments if applicable)
- `qcom/sm8250/Samsung/r8q/adsp.mbn`
- `qcom/sm8250/Samsung/r8q/cdsp.mbn`
- `qcom/sm8250/Samsung/r8q/slpi.mbn`
- `qcom/sm8250/Samsung/r8q/venus.mbn`
- `ath11k/QCA6390/hw2.0/` (`amss.bin`, `m3.bin`, `board-2.bin`)
- `qca/` Bluetooth NVM/rampatch files for QCA6390

## Building Locally

```bash
export ARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-

make samsung_defconfig
./scripts/config --file .config --set-str INITRAMFS_SOURCE ""
make olddefconfig

make -j$(nproc) Image.gz dtbs modules
```

Key build outputs for `r8q`:
- Kernel image: `arch/arm64/boot/Image.gz`
- Device Tree Blob: `arch/arm64/boot/dts/qcom/sm8250-samsung-r8q.dtb`

Automated CI builds publish outputs under `builds/sm8250/kernel/` (`Image.gz` + DTBs) and `builds/sm8250/kernel-modules/` (`Image.gz`, DTBs, bootable Kali `arm64` `initrd.img` with `unl0kr`, `modules.tar.gz`, and Android header-v2 `boot-r8q.img`). To install the kernel modules onto your Kali rootfs:

```bash
sudo tar -C / -xzf modules.tar.gz
sudo depmod -a 7.1.5-r8q-nhpro
```

## USB OTG Role Switching (NetHunter Pro)

`&usb_1_dwc3` defaults to `peripheral` mode for USB gadgets (HID, RNDIS, ECM, Mass Storage). To attach external USB Wi-Fi adapters or USB Ethernet dongles, switch the controller to `host` mode:

```bash
# Switch to USB Host mode (external Wi-Fi / Ethernet adapters)
echo host | sudo tee /sys/class/usb_role/a600000.usb-role-switch/role

# Switch back to USB Device/Gadget mode (NetHunter USB Arsenal)
echo device | sudo tee /sys/class/usb_role/a600000.usb-role-switch/role
```
