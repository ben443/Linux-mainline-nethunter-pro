#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Runs inside a linux/arm64 kalilinux/kali-rolling container to produce a
# bootable Kali NetHunter Pro initrd.img with unl0kr and r8q touch rules.
set -euo pipefail

: "${KERNEL_RELEASE:?KERNEL_RELEASE must be set}"
: "${HOST_UID:?HOST_UID must be set}"
: "${HOST_GID:?HOST_GID must be set}"

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
	initramfs-tools \
	busybox \
	udev \
	kmod \
	e2fsprogs \
	f2fs-tools \
	dosfstools \
	util-linux \
	cryptsetup-initramfs \
	unl0kr

# Use gzip for U-Boot, Mu-Silicium, and Android boot.img compatibility.
sed -i 's/^COMPRESS=.*/COMPRESS=gzip/' /etc/initramfs-tools/initramfs.conf
echo 'RESUME=none' > /etc/initramfs-tools/conf.d/resume

mkdir -p /etc/cryptsetup-initramfs
echo 'CRYPTSETUP=y' > /etc/cryptsetup-initramfs/conf-hook

# Tag both r8q touchscreen controllers for libinput/unl0kr in initramfs.
mkdir -p /etc/udev/rules.d
cat <<'EOF' > /etc/udev/rules.d/90-r8q-touchscreen.rules
ACTION=="add|change", SUBSYSTEM=="input", ATTRS{name}=="FTS5CU56A Touchscreen", ENV{ID_INPUT}="1", ENV{ID_INPUT_TOUCHSCREEN}="1"
ACTION=="add|change", SUBSYSTEM=="input", ATTRS{name}=="Zinitix*", ENV{ID_INPUT}="1", ENV{ID_INPUT_TOUCHSCREEN}="1"
EOF

# Ensure unl0kr, its keyscript/config, and r8q touchscreen rules are always packed.
cat <<'EOF' > /etc/initramfs-tools/hooks/r8q-unl0kr
#!/bin/sh
PREREQ=""
prereqs()
{
	echo "$PREREQ"
}
case "$1" in
prereqs)
	prereqs
	exit 0
	;;
esac

. /usr/share/initramfs-tools/hook-functions

if [ -x /usr/bin/unl0kr ]; then
	copy_exec /usr/bin/unl0kr /usr/bin
fi
if [ -f /etc/unl0kr.conf ]; then
	copy_file config /etc/unl0kr.conf /etc/unl0kr.conf
fi
if [ -x /usr/share/initramfs-tools/scripts/unl0kr-keyscript ]; then
	copy_exec /usr/share/initramfs-tools/scripts/unl0kr-keyscript /usr/share/initramfs-tools/scripts
fi
if [ -f /etc/udev/rules.d/90-r8q-touchscreen.rules ]; then
	mkdir -p "$DESTDIR/etc/udev/rules.d"
	cp -a /etc/udev/rules.d/90-r8q-touchscreen.rules "$DESTDIR/etc/udev/rules.d/"
fi
EOF
chmod 0755 /etc/initramfs-tools/hooks/r8q-unl0kr

if [ ! -d "/lib/modules/$KERNEL_RELEASE" ] && [ -d "/usr/lib/modules/$KERNEL_RELEASE" ]; then
	mkdir -p /lib/modules
	ln -s "/usr/lib/modules/$KERNEL_RELEASE" "/lib/modules/$KERNEL_RELEASE"
fi

mkinitramfs -o /out/initrd.img "$KERNEL_RELEASE"
chown "$HOST_UID:$HOST_GID" /out/initrd.img
chmod 0644 /out/initrd.img
