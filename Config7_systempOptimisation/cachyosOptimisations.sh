#!/bin/bash

# Optimisations ported from CachyOS to vanilla Arch.
#
# Everything here comes from https://github.com/CachyOS/CachyOS-Settings
# and is limited to what works on the STOCK arch "linux" kernel using
# packages from the OFFICIAL repos only (no AUR, no paru).
#
# See README.md in this folder for what was deliberately left out and why.

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------

function cachyPacInstall {
	sudo pacman -S $@ --needed --noconfirm
}

# cachyWriteFile <path> reads the file body from stdin and writes it as root
function cachyWriteFile {
	sudo mkdir -p "$(dirname "$1")"
	sudo tee "$1" >/dev/null
	echo "wrote $1"
}

# ---------------------------------------------------------------------------
# 1. zram swap
# ---------------------------------------------------------------------------

function cachyEnableZram {
	cachyPacInstall zram-generator

	cachyWriteFile /etc/systemd/zram-generator.conf <<-'EOF'
		# CachyOS defaults: zram sized to full RAM, zstd compressed,
		# higher priority than any on-disk swap so it is used first.
		[zram0]
		compression-algorithm = zstd
		zram-size = ram
		swap-priority = 100
		fs-type = swap
	EOF

	# swappiness and page-cluster are set HERE rather than in the general
	# sysctl file, because these values are only correct when the swap
	# device is zram. On a spinning-disk or SSD swap partition a swappiness
	# of 150 would thrash.
	cachyWriteFile /etc/udev/rules.d/30-zram.rules <<-'EOF'
		# With zram it is better to page out anonymous pages rather than evict
		# page cache: decompressing from zram is far cheaper than re-reading
		# from disk. Hence swappiness well above 100.
		# page-cluster 0 because zram has no seek penalty, so reading swap
		# pages in batches of 8 just wastes decompression cycles.
		# zswap is disabled because it sits in front of zram and breaks the
		# compressed page accounting.
		ACTION=="change", KERNEL=="zram0", ATTR{initstate}=="1", \
		    SYSCTL{vm.swappiness}="150", SYSCTL{vm.page-cluster}="0", \
		    RUN+="/bin/sh -c 'echo N > /sys/module/zswap/parameters/enabled'"
	EOF

	sudo systemctl daemon-reload
	sudo udevadm control --reload-rules
	sudo systemctl start systemd-zram-setup@zram0.service
	swapon --show
}

echo ""
echo "cachyEnableZram --> zstd zram swap sized to RAM at priority 100,"
echo "plus the swappiness/page-cluster/zswap settings that go with it"

# ---------------------------------------------------------------------------
# 2. virtual memory sysctl tuning
# ---------------------------------------------------------------------------

function cachyApplyVmSysctl {
	cachyWriteFile /etc/sysctl.d/70-cachyos-vm.conf <<-'EOF'
		# Make the kernel less eager to throw away dentry and inode caches.
		# Do not set this to 0, that can produce out-of-memory conditions.
		vm.vfs_cache_pressure = 50

		# Cap dirty page writeback by absolute size instead of percent of RAM.
		# A process generating writes starts writing back at 256 MiB,
		# the background flusher kicks in at 64 MiB.
		vm.dirty_bytes = 268435456
		vm.dirty_background_bytes = 67108864

		# Flusher threads wake up every 15s instead of every 5s.
		vm.dirty_writeback_centisecs = 1500

		# Disable the NMI watchdog: one less thing running per cpu,
		# slightly lower power draw, marginally faster boot.
		kernel.nmi_watchdog = 0

		# Allow unprivileged user namespaces (rootless containers, bwrap).
		kernel.unprivileged_userns_clone = 1

		# Keep kernel messages off the console.
		kernel.printk = 3 3 3 3

		# Hide kernel pointers in /proc from unprivileged users.
		kernel.kptr_restrict = 2

		# Bigger receive backlog, helps avoid dropped packets on fast links.
		net.core.netdev_max_backlog = 4096
	EOF

	sudo sysctl --system | grep -A20 "70-cachyos-vm.conf"
}

echo ""
echo "cachyApplyVmSysctl --> CachyOS vm/dirty-writeback/netdev sysctl tuning"
echo "(swappiness and page-cluster are handled by cachyEnableZram instead)"

# ---------------------------------------------------------------------------
# 3. transparent huge pages
# ---------------------------------------------------------------------------

function cachyApplyThpTweaks {
	cachyWriteFile /etc/tmpfiles.d/thp.conf <<-'EOF'
		# defer+madvise: never stall an allocating process to compact memory,
		# unless it explicitly asked for hugepages with madvise. Helps
		# anything built on tcmalloc.
		w! /sys/kernel/mm/transparent_hugepage/defrag - - - - defer+madvise
	EOF

	cachyWriteFile /etc/tmpfiles.d/thp-shrinker.conf <<-'EOF'
		# THP shrinker, kernel 6.12+. Default is 511 out of 512.
		# The arch kernel ships transparent_hugepage=always, which
		# overprovisions hugepages in sparsely used memory and inflates RSS.
		# 409 splits any hugepage that is more than 80% zero-filled, which
		# brings memory use back down to roughly madvise levels while keeping
		# the performance benefit.
		w! /sys/kernel/mm/transparent_hugepage/khugepaged/max_ptes_none - - - - 409
	EOF

	sudo systemd-tmpfiles --create
	echo -n "defrag now:      "; cat /sys/kernel/mm/transparent_hugepage/defrag
	echo -n "max_ptes_none:   "; cat /sys/kernel/mm/transparent_hugepage/khugepaged/max_ptes_none
}

echo ""
echo "cachyApplyThpTweaks --> THP defrag=defer+madvise and the 6.12 THP"
echo "shrinker set to 409, which cuts the RSS bloat from THP=always"

# ---------------------------------------------------------------------------
# 4. per-device io schedulers
# ---------------------------------------------------------------------------

function cachyApplyIoSchedulers {
	cachyWriteFile /etc/udev/rules.d/60-ioschedulers.rules <<-'EOF'
		# HDD: bfq, it is the only scheduler that handles seek cost well.
		ACTION=="add|change", KERNEL=="sd[a-z]*", ATTR{queue/rotational}=="1", \
		    ATTR{queue/scheduler}="bfq"

		# SATA/eMMC SSD: mq-deadline, cheap and keeps latency bounded.
		ACTION=="add|change", KERNEL=="sd[a-z]*|mmcblk[0-9]*", ATTR{queue/rotational}=="0", \
		    ATTR{queue/scheduler}="mq-deadline"

		# NVMe: kyber. Arch defaults to "none" which maximises raw throughput
		# but lets a heavy writer starve interactive reads. kyber costs a
		# little peak throughput and buys back latency fairness.
		ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/rotational}=="0", \
		    ATTR{queue/scheduler}="kyber"
	EOF

	sudo udevadm control --reload-rules
	sudo udevadm trigger --subsystem-match=block
	listSchedulers
}

echo ""
echo "cachyApplyIoSchedulers --> bfq for hdd, mq-deadline for sata ssd,"
echo "kyber for nvme, applied by udev on every device add"

# ---------------------------------------------------------------------------
# 5. sched_ext / scx schedulers
# ---------------------------------------------------------------------------

# The stock arch kernel is built with CONFIG_SCHED_CLASS_EXT=y, so the
# pluggable BPF schedulers CachyOS is known for run on vanilla arch with no
# custom kernel at all. Check with: cat /sys/kernel/sched_ext/state

function cachyInstallSchedExt {
	if [ ! -d /sys/kernel/sched_ext ]; then
		echo "this kernel was not built with CONFIG_SCHED_CLASS_EXT, aborting"
		return 1
	fi
	cachyPacInstall scx-scheds
	echo ""
	echo "available schedulers:"
	ls /usr/bin/scx_*
	echo ""
	echo "try one live with: cachyTryScxScheduler scx_lavd"
	echo "make it permanent with: cachyEnableScxScheduler scx_lavd"
}

echo ""
echo "cachyInstallSchedExt --> installs scx-scheds from extra. The stock arch"
echo "kernel already has sched_ext built in, so no custom kernel is needed"

function cachyTryScxScheduler {
	echo "running $1 in the foreground, ctrl-c returns to the default scheduler"
	sudo "$1" "${@:2}"
}

echo ""
echo "cachyTryScxScheduler [scx_lavd|scx_bpfland|scx_rusty|...] --> runs a"
echo "sched_ext scheduler in the foreground so you can A/B it, ctrl-c to revert"

function cachyEnableScxScheduler {
	local sched="${1:-scx_lavd}"
	cachyWriteFile /etc/default/scx <<-EOF
		# scx_lavd    - latency aware, tuned for gaming and desktop interactivity
		# scx_bpfland - interactive workload prioritising, good general desktop
		# scx_rusty   - multi-domain, better for many-core throughput work
		# scx_flash   - EDF based, predictable latency
		SCX_SCHEDULER=${sched}
		SCX_FLAGS=''
	EOF
	sudo systemctl enable --now scx.service
	systemctl status scx.service --no-pager
	cat /sys/kernel/sched_ext/state
}

echo ""
echo "cachyEnableScxScheduler [scheduler] --> writes /etc/default/scx and"
echo "enables scx.service at boot, defaults to scx_lavd"

# ---------------------------------------------------------------------------
# 6. ananicy-cpp process auto-nicing
# ---------------------------------------------------------------------------

function cachyInstallAnanicy {
	cachyPacInstall ananicy-cpp

	# The rule set is what actually does the work, and CachyOS maintains the
	# best maintained one. It is plain data, no packages involved.
	local tmp
	tmp="$(mktemp -d)"
	git clone --depth 1 https://github.com/CachyOS/ananicy-rules.git "$tmp/rules" || return 1
	sudo mkdir -p /etc/ananicy.d
	sudo cp -r "$tmp/rules/." /etc/ananicy.d/
	sudo rm -rf /etc/ananicy.d/.git /etc/ananicy.d/.github
	rm -rf "$tmp"

	sudo systemctl enable --now ananicy-cpp.service
	systemctl status ananicy-cpp.service --no-pager
}

echo ""
echo "cachyInstallAnanicy --> ananicy-cpp from extra plus the CachyOS rule set,"
echo "auto-applies nice/ioclass/sched policy per process so a compile job"
echo "cannot make the desktop stutter"

# ---------------------------------------------------------------------------
# 7. systemd and journald
# ---------------------------------------------------------------------------

function cachyApplySystemdTweaks {
	cachyWriteFile /etc/systemd/system.conf.d/00-timeout.conf <<-'EOF'
		[Manager]
		DefaultTimeoutStartSec=15s
		DefaultTimeoutStopSec=10s
	EOF

	cachyWriteFile /etc/systemd/system.conf.d/10-limits.conf <<-'EOF'
		[Manager]
		DefaultLimitNOFILE=2048:2097152
	EOF

	cachyWriteFile /etc/systemd/user.conf.d/10-limits.conf <<-'EOF'
		[Manager]
		DefaultLimitNOFILE=1024:1048576
	EOF

	cachyWriteFile /etc/systemd/journald.conf.d/00-journal-size.conf <<-'EOF'
		[Journal]
		SystemMaxUse=50M
	EOF

	# Delegating these controllers to the user slice lets ananicy, systemd-oomd
	# and the scx schedulers actually act on user processes.
	cachyWriteFile /etc/systemd/system/user@.service.d/delegate.conf <<-'EOF'
		[Service]
		Delegate=cpu cpuset io memory pids
	EOF

	sudo systemctl daemon-reload
	echo "shutdown timeout dropped to 10s, journal capped at 50M"
}

echo ""
echo "cachyApplySystemdTweaks --> 10s shutdown timeout, 50M journal cap,"
echo "raised file descriptor limits and cgroup delegation to the user slice"

# ---------------------------------------------------------------------------
# 8. watchdog timers
# ---------------------------------------------------------------------------

function cachyDisableWatchdogs {
	cachyWriteFile /etc/modprobe.d/watchdog-blacklist.conf <<-'EOF'
		# These hardware watchdogs are only useful on servers that must
		# self-reboot on a hang. On a desktop they are load and power for
		# nothing. sp5100_tco is the AMD one, iTCO_wdt the intel one.
		blacklist sp5100_tco
		blacklist iTCO_wdt
	EOF
	echo "takes effect on next boot, rebuild initramfs if these are in MODULES"
}

echo ""
echo "cachyDisableWatchdogs --> blacklists the amd and intel hardware watchdog"
echo "modules, pairs with kernel.nmi_watchdog=0 from cachyApplyVmSysctl"

# ---------------------------------------------------------------------------
# 9. ntsync for wine and proton
# ---------------------------------------------------------------------------

function cachyEnableNtsync {
	if ! modinfo ntsync >/dev/null 2>&1; then
		echo "ntsync not available in this kernel, needs 6.14 or newer"
		return 1
	fi
	cachyWriteFile /etc/modules-load.d/ntsync.conf <<-'EOF'
		ntsync
	EOF
	sudo modprobe ntsync
	ls -l /dev/ntsync
}

echo ""
echo "cachyEnableNtsync --> loads the ntsync module at boot. Wine and Proton"
echo "use it instead of esync/fsync for NT synchronisation primitives"

# ---------------------------------------------------------------------------
# 10. graphics: mesa and vulkan
# ---------------------------------------------------------------------------
#
# House rule for this repo: prefer the open source mesa stack. RADV for amd,
# NVK for nvidia, zink for OpenGL on top of vulkan. Everything below is in the
# official repos. The proprietary nvidia bits are at the end of this section,
# clearly separated, for the cases where nothing else will do.

function cachyInstallMesaVulkan {
	cachyPacInstall mesa lib32-mesa mesa-utils \
		vulkan-icd-loader lib32-vulkan-icd-loader \
		vulkan-radeon lib32-vulkan-radeon \
		vulkan-nouveau lib32-vulkan-nouveau \
		vulkan-mesa-implicit-layers lib32-vulkan-mesa-implicit-layers \
		vulkan-tools
	cachyShowVulkanDrivers
}

echo ""
echo "cachyInstallMesaVulkan --> the full open source graphics stack from the"
echo "official repos: mesa, RADV for amd, NVK for nvidia, 32 bit for steam"

function cachyShowVulkanDrivers {
	echo "=== installed vulkan ICDs ==="
	ls /usr/share/vulkan/icd.d/ 2>/dev/null
	echo ""
	echo "=== devices vulkan can actually see ==="
	vulkaninfo --summary 2>/dev/null | grep -E "GPU[0-9]|driverName|driverInfo|deviceName" \
		|| echo "install vulkan-tools for vulkaninfo"
	echo ""
	echo "=== current GL renderer ==="
	glxinfo -B 2>/dev/null | grep -E "OpenGL renderer|OpenGL version" \
		|| echo "install mesa-utils for glxinfo"
}

echo ""
echo "cachyShowVulkanDrivers --> which vulkan ICDs are installed, which GPUs"
echo "vulkan sees, and what is currently rendering GL"

function cachyAmdgpuForceModernDriver {
	# Southern Islands (GCN 1.0) and Sea Islands (GCN 2.x) cards default to
	# the old radeon driver. amdgpu is the maintained one and is what mesa
	# RADV needs, so force the handoff.
	cachyWriteFile /etc/modprobe.d/amdgpu.conf <<-'EOF'
		options amdgpu si_support=1 cik_support=1
		options radeon si_support=0 cik_support=0
	EOF
	echo "rebuilding initramfs"
	sudo mkinitcpio -P
}

echo ""
echo "cachyAmdgpuForceModernDriver --> makes old GCN 1.0/2.x amd cards use the"
echo "amdgpu driver instead of radeon, so they get RADV vulkan. AMD ONLY"

function cachyZinkRun {
	# Route OpenGL through vulkan via mesa's zink gallium driver. Useful when
	# a card's vulkan driver is in better shape than its GL driver, which is
	# currently the case for NVK.
	MESA_LOADER_DRIVER_OVERRIDE=zink \
	GALLIUM_DRIVER=zink \
	__GLX_VENDOR_LIBRARY_NAME=mesa \
	__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json \
		"$@"
}

echo ""
echo "cachyZinkRun [command] --> runs a program with OpenGL translated to"
echo "vulkan through mesa zink, e.g. cachyZinkRun glxinfo -B"

# Resolve an ICD manifest by name prefix. Mesa dropped the .x86_64 suffix at
# some point, so glob rather than hardcode either spelling.
function cachyResolveIcd {
	local hit
	hit="$(ls /usr/share/vulkan/icd.d/${1}_icd*.json 2>/dev/null | head -1)"
	if [ -z "$hit" ]; then
		echo "no ${1} vulkan ICD found in /usr/share/vulkan/icd.d" >&2
		return 1
	fi
	echo "$hit"
}

# Pin an app to one vulkan driver when several ICDs are installed and the
# loader picks the wrong one. VK_DRIVER_FILES is the current variable,
# VK_ICD_FILENAMES is set too for older loaders.
function cachyForceVulkanDriver {
	local icd
	icd="$(cachyResolveIcd "$1")" || return 1
	shift
	echo "using $icd" >&2
	VK_DRIVER_FILES="$icd" VK_ICD_FILENAMES="$icd" "$@"
}

echo ""
echo "cachyForceVulkanDriver [radeon|nouveau|nvidia] [command] --> forces a"
echo "program onto one vulkan driver when the loader guesses wrong"

function cachyForceRadv {
	cachyForceVulkanDriver radeon "$@"
}

echo ""
echo "cachyForceRadv [command] --> forces a program onto mesa RADV, the open"
echo "source vulkan driver for amd cards"

function cachyForceNvk {
	cachyForceVulkanDriver nouveau "$@"
}

echo ""
echo "cachyForceNvk [command] --> forces a program onto mesa NVK, the open"
echo "source vulkan driver for nvidia cards"

# --- proprietary nvidia, only if the open stack genuinely cannot do the job ---

function cachyNvidiaProprietaryTweaks {
	echo "note: this repo prefers mesa RADV and NVK. Only use this if you are"
	echo "already committed to the nvidia kernel driver."
	cachyWriteFile /etc/modprobe.d/nvidia-cachyos.conf <<-'EOF'
		# NVreg_InitializeSystemMemoryAllocations=0 skips zeroing system memory
		# before handing it to the GPU. Faster and uses less memory, but a
		# process could read another process's leftover GPU memory. Delete
		# this file if that tradeoff is not acceptable.
		options nvidia NVreg_InitializeSystemMemoryAllocations=0
	EOF
	echo "rebuilding initramfs so the option is picked up"
	sudo mkinitcpio -P
}

echo ""
echo "cachyNvidiaProprietaryTweaks --> skips zeroing GPU memory allocations on"
echo "the nvidia kernel driver. Faster, minor security tradeoff. Prefer mesa"

function cachyNvidiaLaptopPowerManagement {
	# Only for laptops with a Turing or newer mobile dGPU. On a desktop card
	# this does nothing useful and can cause the GPU to drop off the bus.
	cachyWriteFile /etc/modprobe.d/nvidia-runtime-pm.conf <<-'EOF'
		options nvidia NVreg_DynamicPowerManagement=0x02
	EOF

	cachyWriteFile /etc/udev/rules.d/71-nvidia.rules <<-'EOF'
		ACTION=="add|bind", SUBSYSTEM=="pci", DRIVERS=="nvidia", \
		    ATTR{vendor}=="0x10de", ATTR{class}=="0x03[0-9]*", \
		    TEST=="power/control", ATTR{power/control}="auto"

		ACTION=="remove|unbind", SUBSYSTEM=="pci", DRIVERS=="nvidia", \
		    ATTR{vendor}=="0x10de", ATTR{class}=="0x03[0-9]*", \
		    TEST=="power/control", ATTR{power/control}="on"
	EOF
	sudo mkinitcpio -P
}

echo ""
echo "cachyNvidiaLaptopPowerManagement --> runtime power management so a mobile"
echo "dGPU can power down when idle. LAPTOPS ONLY, do not run this on a desktop"

# ---------------------------------------------------------------------------
# 10b. desktop latency: sata link power and audio
# ---------------------------------------------------------------------------

function cachyDesktopLatencyTweaks {
	cachyWriteFile /etc/udev/rules.d/50-sata.rules <<-'EOF'
		# SATA Active Link Power Management set to max_performance. Costs a
		# couple of watts, removes the wakeup latency spike on first access.
		ACTION=="add", SUBSYSTEM=="scsi_host", KERNEL=="host*", \
		    ATTR{link_power_management_supported}=="1", \
		    ATTR{link_power_management_policy}=="*", \
		    ATTR{link_power_management_policy}="max_performance"
	EOF

	cachyWriteFile /etc/modprobe.d/audio-powersave.conf <<-'EOF'
		# snd_hda_intel power saving causes audible crackle and pops on a lot
		# of onboard codecs when the controller wakes back up. Off on a desktop.
		options snd_hda_intel power_save=0
	EOF

	# Lets pipewire and other realtime audio clients request low latency
	# without running as root.
	cachyWriteFile /etc/udev/rules.d/99-cpu-dma-latency.rules <<-'EOF'
		DEVPATH=="/devices/virtual/misc/cpu_dma_latency", OWNER="root", GROUP="audio", MODE="0660"
	EOF

	cachyWriteFile /etc/security/limits.d/20-audio.conf <<-'EOF'
		@audio - rtprio 99
		@audio - nice  -11
	EOF

	sudo udevadm control --reload-rules
	echo "if you are not in the audio group: sudo usermod -aG audio \$USER"
}

echo ""
echo "cachyDesktopLatencyTweaks --> sata link power to max_performance, audio"
echo "power saving off to stop crackle, realtime priority for the audio group"

# ---------------------------------------------------------------------------
# 11. tcp bbr
# ---------------------------------------------------------------------------

function cachyEnableBbr {
	sudo modprobe tcp_bbr
	cachyWriteFile /etc/sysctl.d/71-network-bbr.conf <<-'EOF'
		# CachyOS ships BBRv3 in their kernel. Mainline has BBRv1, which is
		# still a large improvement over cubic on lossy or high latency links.
		# fq is the queueing discipline BBR is designed to pace through.
		net.core.default_qdisc = fq
		net.ipv4.tcp_congestion_control = bbr
	EOF
	sudo sysctl --system >/dev/null
	sysctl net.ipv4.tcp_congestion_control net.core.default_qdisc
}

echo ""
echo "cachyEnableBbr --> switches tcp congestion control from cubic to bbr"
echo "with the fq qdisc. Mainline BBRv1, not the BBRv3 in the cachy kernel"

# ---------------------------------------------------------------------------
# 12. convenience wrappers
# ---------------------------------------------------------------------------

function cachyApplyAllSafe {
	cachyApplyVmSysctl
	cachyApplyThpTweaks
	cachyApplyIoSchedulers
	cachyApplySystemdTweaks
	cachyDisableWatchdogs
	cachyDesktopLatencyTweaks
	cachyEnableZram
	echo ""
	echo "done. reboot, then consider cachyInstallSchedExt and cachyInstallAnanicy"
}

echo ""
echo "cachyApplyAllSafe --> applies the hardware independent tweaks: sysctl,"
echo "thp, io schedulers, systemd, watchdogs, audio/sata latency, zram."
echo "Leaves graphics, scx, ananicy and bbr to be chosen individually"

function cachyShowStatus {
	echo "=== kernel ==="
	uname -r
	echo -n "sched_ext:        "; cat /sys/kernel/sched_ext/state 2>/dev/null || echo "not supported"
	echo ""
	echo "=== memory ==="
	sysctl vm.swappiness vm.vfs_cache_pressure vm.page-cluster \
		vm.dirty_bytes vm.dirty_background_bytes
	echo -n "thp enabled:      "; cat /sys/kernel/mm/transparent_hugepage/enabled
	echo -n "thp defrag:       "; cat /sys/kernel/mm/transparent_hugepage/defrag
	echo -n "thp max_ptes_none:"; cat /sys/kernel/mm/transparent_hugepage/khugepaged/max_ptes_none
	echo ""
	echo "=== swap ==="
	swapon --show
	echo -n "zswap enabled:    "; cat /sys/module/zswap/parameters/enabled 2>/dev/null
	echo ""
	echo "=== io ==="
	grep "" /sys/block/*/queue/scheduler 2>/dev/null
	echo ""
	echo "=== network ==="
	sysctl -n net.ipv4.tcp_congestion_control net.core.default_qdisc
	echo ""
	echo "=== services ==="
	for s in scx.service ananicy-cpp.service systemd-zram-setup@zram0.service; do
		printf "%-36s %s\n" "$s" "$(systemctl is-active $s 2>/dev/null)"
	done
}

echo ""
echo "cachyShowStatus --> prints every value these functions touch, so you can"
echo "see what is actually applied before and after"
echo ""
