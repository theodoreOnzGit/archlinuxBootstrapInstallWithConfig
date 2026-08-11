# System Optimisation

Two scripts here:

- `optimisation.sh` — the original grab bag: io scheduler helpers, system bell,
  power/thermal daemons, overscan fixes.
- `cachyosOptimisations.sh` — tweaks ported from
  [CachyOS](https://github.com/CachyOS/CachyOS-Settings) to vanilla Arch.

Source them and every function prints its own one line description, same as the
rest of this repo:

```bash
source Config7_systempOptimisation/cachyosOptimisations.sh
cachyShowStatus        # see what is currently set
cachyApplyAllSafe      # apply the hardware independent set
```

## Rules this port sticks to

1. **Stock Arch `linux` kernel only.** Nothing here needs a custom kernel.
2. **Official repos only.** No AUR, no paru. Every package used
   (`zram-generator`, `scx-scheds`, `ananicy-cpp`, `irqbalance`, `mesa`,
   `vulkan-radeon`, `vulkan-nouveau`) is in `core`/`extra`/`multilib`.
   Anything not packaged gets built from source with `cargo install`.
3. **Mesa and Vulkan over proprietary drivers.** RADV for AMD, NVK for NVIDIA,
   zink for OpenGL on top of Vulkan. The proprietary NVIDIA functions exist but
   are fenced off at the bottom of the graphics section.

## The useful surprise

A lot of what CachyOS is famous for is **already in the stock Arch kernel**.
Checked against `/proc/config.gz` on `linux 7.1.6-arch1-1`:

| Feature | CachyOS | Stock Arch |
| --- | --- | --- |
| `CONFIG_HZ` | 1000 | **1000** |
| Preemption | `PREEMPT` full | **`CONFIG_PREEMPT=y`** |
| sched_ext (BPF schedulers) | yes | **`CONFIG_SCHED_CLASS_EXT=y`** |
| ntsync | yes | **`CONFIG_NTSYNC=m`** |
| BBR | v3 | v1 (`CONFIG_TCP_CONG_BBR=m`) |

So the headline scheduler work — `scx_lavd`, `scx_bpfland`, `scx_rusty` — runs
on vanilla Arch with `pacman -S scx-scheds` and no kernel swap at all. Confirm
with `cat /sys/kernel/sched_ext/state`.

That leaves the real CachyOS delta as **userspace configuration**, which is
exactly what got ported here.

## What each function does

| Function | Source in CachyOS-Settings |
| --- | --- |
| `cachyEnableZram` | `usr/lib/systemd/zram-generator.conf`, `udev/rules.d/30-zram.rules` |
| `cachyApplyVmSysctl` | `usr/lib/sysctl.d/70-cachyos-settings.conf` |
| `cachyApplyThpTweaks` | `usr/lib/tmpfiles.d/thp.conf`, `thp-shrinker.conf` |
| `cachyApplyIoSchedulers` | `usr/lib/udev/rules.d/60-ioschedulers.rules` |
| `cachyInstallSchedExt` / `cachyEnableScxScheduler` | the `linux-cachyos` `_cpusched` idea, done with mainline sched_ext |
| `cachyInstallAnanicy` | `CachyOS/ananicy-rules` |
| `cachyApplySystemdTweaks` | `systemd/system.conf.d/`, `journald.conf.d/`, `user@.service.d/delegate.conf` |
| `cachyDisableWatchdogs` | `usr/lib/modprobe.d/blacklist.conf` |
| `cachyEnableNtsync` | `usr/lib/modules-load.d/ntsync.conf` |
| `cachyInstallMesaVulkan`, `cachyZinkRun`, `cachyForceRadv`, `cachyForceNvk` | `usr/bin/zink-run` plus this repo's mesa first rule |
| `cachyAmdgpuForceModernDriver` | `usr/lib/modprobe.d/amdgpu.conf` |
| `cachyDesktopLatencyTweaks` | `udev/rules.d/50-sata.rules`, `20-audio-pm.rules`, `99-cpu-dma-latency.rules`, `limits.d/20-audio.conf` |
| `cachyNvidiaProprietaryTweaks` | `usr/lib/modprobe.d/nvidia.conf`, `udev/rules.d/71-nvidia.rules` |
| `cachyEnableBbr` | the `_tcp_bbr3` kernel option, using mainline BBRv1 |

## A catch with NVK

`vulkan-nouveau` (NVK) is the open source Vulkan driver for NVIDIA cards, but it
only works when the **`nouveau` kernel driver** is bound to the GPU. If
`nvidia` or `nvidia-open` is loaded, the NVK ICD is installed but enumerates
zero devices, and `cachyForceNvk` will find nothing:

```bash
cachyForceNvk vulkaninfo --summary   # empty output means nouveau is not bound
lsmod | grep -E "^(nvidia|nouveau)"  # check which one you are actually on
```

Note that `nvidia-open` is the open source *kernel module*, not the open source
*userspace driver* — it still uses NVIDIA's proprietary Vulkan and GL
userspace. Going fully open on NVIDIA means dropping to `nouveau` + NVK, which
on Turing and newer works via GSP firmware but is still slower than the
proprietary stack for games.

`cachyZinkRun` works regardless of which driver is loaded, since it only
translates GL to whatever Vulkan driver is active.

## Deliberate deviations from upstream CachyOS

- **`vm.swappiness` and `vm.page-cluster` moved into `cachyEnableZram`.**
  CachyOS puts `swappiness=100` in the global sysctl file and then bumps it to
  150 from a udev rule once zram appears. Those values are only correct when
  swap is compressed RAM. If you have a swap partition and no zram, a
  swappiness of 100+ with `page-cluster=0` will thrash the disk. Coupling them
  to the zram function means you cannot get the bad combination by accident.

- **`fs.file-max = 2097152` dropped.** Current kernels default this to
  `LONG_MAX` (`9223372036854775807`). CachyOS's value is a *reduction*. The
  limit that actually bites is per process `NOFILE`, which
  `cachyApplySystemdTweaks` raises.

- **NVIDIA `NVreg_DynamicPowerManagement=0x02` split into its own function.**
  Upstream applies it system wide. It is meant for Turing and newer *mobile*
  dGPUs; on a desktop card it does nothing useful and can drop the GPU off the
  bus. Now `cachyNvidiaLaptopPowerManagement`, laptops only.

- **NVMe `kyber` is a real tradeoff, not a free win.** Arch defaults to `none`,
  which maximises raw throughput. `kyber` gives up a little peak throughput to
  stop a heavy writer starving interactive reads. Keep `none` if you benchmark
  sequential IO for a living.

- **`net.core.default_qdisc = fq` added** alongside BBR. Upstream sets BBR at
  the kernel config level; BBR wants to pace through `fq` to behave properly.

## Not ported, and why

| CachyOS thing | Why it is not here |
| --- | --- |
| BORE / BMQ schedulers, `-O3`, LTO, `x86-64-v3` kernel builds | Needs a custom kernel. Out of scope per the rules above. `scx-scheds` covers most of the scheduler benefit. |
| BBRv3 | Kernel patch. Mainline BBRv1 is used instead. |
| `x86-64-v3` rebuilt repos (CachyOS repos, ALHP) | Replaces core system packages from a third party binary repo, including `linux` itself. Measured gains outside of a few numeric workloads are small. Not worth the trust surface for this repo. |
| `uksmd` | AUR only. Would need packaging or a source build. |
| `proton-cachyos`, `wine-cachyos` | Patched Wine builds, not configuration. |
| `chwd`, Calamares, the installer, themes, wallpapers | Distro plumbing, this repo already has its own. |
| `NetworkManager dns=systemd-resolved` | A policy choice, not an optimisation. Belongs in `Step5_Networking` if wanted. |
| `timesyncd` pointed at Cloudflare NTP | Preference, not performance. |

## Verifying it worked

```bash
cachyShowStatus
```

Some of it only takes effect after a reboot: the watchdog blacklist, the NVIDIA
and amdgpu modprobe options, and anything that rebuilds the initramfs.

To A/B a sched_ext scheduler without committing to it:

```bash
cachyInstallSchedExt
cachyTryScxScheduler scx_lavd    # ctrl-c drops back to the default EEVDF
```
