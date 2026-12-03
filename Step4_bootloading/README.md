# Introduction 

bootloading is one of the most challenging parts to get right in Arch.
To understand bootloading, we will need some context about the boot process.
This makes manually setting boot directory, as with anything else in 
Arch, quite an involved process.

Of course, there can be a set of instructions given provided you know what 
you are doing.

Will probably write those out here later.

# Boot process 

For boot process, your firmware manager will look for a BIOS or UEFI 
partition. This BIOS or UEFI will be the first entry that the computer looks 
for in order to boot.

The boot process can be summarised (ish) as:

1. Look for UEFI partition on the appropriate disk. This is selected in 
the boot selection menu in the UEFI-firmware settings. 
2. look for an executable within said UEFI partition, eg GRUB
3. GRUB will then load boot entries in its manual based on the grub.cfg file
4. these entries consist of initramfs-linux.img files, which will need to 
be within the grub.cfg file in order to boot.
5. Thereafter, the rest of the boot processes will start, including 
mounting of filesystems.


## UEFI-firmware settings 

Basically, this is where you select your boot device. This is done by 
pressing some key, eg. F1, F2, F7 or F12 shortly after the computer boots 
up. You will need to check the model of your computer to see what key 
to press. 

You then have some sort of menu to select a boot device. This will usually 
have a UEFI bootloader.

## UEFI Bootloader and Partition

Most modern systems use a UEFI bootloader.
This stands for Unified Extensible Firmware Interface (UEFI).

The UEFI boot entries live on a FAT partition, usually FAT32.

So in Arch, we usually make a boot partition for this. We like to call this 
the EFI partition where the bootloader entries live.

To make this partition and make it bootable, we usually:

1. set aside about 1-3GB of space.
2. Format this using FAT, eg. FAT32
3. Use the grub-install command

The most basic way to install it is, when inside the root directory, and 
with the FAT partition mounted at /boot:

```
grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB
```

This installs an bootloader entry at:

```
/boot/EFI/GRUB/grubx64.efi
```

in the FAT partition, otherwise known as the EFI system partition (esp)
within the arch wiki, the file structure is simply:

```
/EFI/GRUB/grubx64.efi
```

Or with the esp:
```
esp/EFI/GRUB/grubx64.efi
```

This grubx64.efi is in a sense an executable which will enable one to boot 
into whatever OS is needed. As with any OS, 


## Grub 

To load the operating system, a grubx64.efi looks for a configuration 
file within the EFI system partition (esp):

```
grub/grub.cfg
```


```
esp/grub/grub.cfg
```

Within the grub.cfg, entries will be loaded as to what operating 
systems are available to boot, and what drivers etc are available.

To generate the grub.cfg, there is an executable file called 
grub-mkconfig 

```
https://wiki.archlinux.org/title/GRUB#Generate_the_main_configuration_file
```

Wherein, you are instructed to do:

```
# grub-mkconfig -o /boot/grub/grub.cfg
```

This basically auto-generates the grub.cfg file within 
the esp, in this case the /boot directory. We could in theory 
write the grub.cfg manually, but we don't deal with this given 
the amount of headache it brings.

Now, the grub.cfg will list all the boot entries needed within it.
The boot entry you want will be the initramfs-linux.img file. 

(TBC)






# Arch Linux Bootloader Debugging — Dell Precision 5820

## Background

During the installation of vanilla Arch Linux on a Dell Precision 5820, we encountered boot failures involving systemd-boot, initramfs and the Btrfs root filesystem.

The objective was to diagnose the boot process, identify the failing stage and recover the installation without unnecessarily reinstalling Arch Linux.

This exercise also demonstrated the differences between bootloader configuration, kernel initialisation and root filesystem mounting.

## 1. System Configuration

The installation used:

- Hardware: Dell Precision 5820
- Firmware: UEFI
- Bootloader: systemd-boot
- Root filesystem: Btrfs
- Storage: SK hynix PC401 NVMe 1 TB
- Desktop environment: KDE Plasma with Wayland
- Graphics: NVIDIA Quadro P4000 using Nouveau

### Partition Layout

| Partition | Purpose |
|---|---|
| `/dev/nvme0n1p1` | EFI System Partition (FAT) |
| `/dev/nvme0n1p2` | Swap partition, approximately 64 GiB |
| `/dev/nvme0n1p3` | Btrfs root filesystem |

The boot process was intended to follow:

```text
UEFI Firmware
    |
    v
systemd-boot
    |
    v
Linux Kernel
    |
    v
initramfs
    |
    v
Btrfs Root Filesystem
    |
    v
systemd
    |
    v
SDDM
    |
    v
KDE Plasma
```

## 2. Initial Boot Failure

After installing Arch Linux, the system was able to launch systemd-boot.

However, Linux subsequently failed to locate or mount the intended root filesystem.

One important symptom involved:

```text
/dev/gpt-auto-root
```

This path is associated with systemd's automatic GPT root partition discovery.

The fact that systemd-boot could launch suggested that the initial firmware-to-bootloader stage was functional.

The failure therefore appeared to occur during kernel initialisation, initramfs execution or root filesystem discovery.

### Important Distinction

A successful bootloader launch does not mean that Linux can successfully mount its root filesystem.

The bootloader and initramfs have different responsibilities.

## 3. Understanding systemd-boot

systemd-boot is a UEFI boot manager.

Unlike GRUB, which can support more complex boot configurations, systemd-boot uses relatively simple boot-entry configuration files.

These are commonly located under:

```text
/boot/loader/entries/
```

when the EFI System Partition is mounted at `/boot`.

A typical entry resembles:

```ini
title Arch Linux
linux /vmlinuz-linux
initrd /initramfs-linux.img
options root=UUID=<ROOT_FILESYSTEM_UUID> rw
```

The actual paths depend on the EFI System Partition and boot layout.

The `root=` parameter tells the kernel and early userspace which filesystem should become the root filesystem.

For Btrfs installations using subvolumes, an additional parameter may be required:

```text
rootflags=subvol=<SUBVOLUME_NAME>
```

This depends on the selected Btrfs layout.

The exact root UUID and subvolume must be verified rather than guessed.

## 4. Investigating Root Filesystem Discovery

The first major investigation concerned the relationship between the boot entry and the Btrfs root filesystem.

Useful commands include:

```bash
lsblk -f
```

This displays block devices, filesystem types and UUIDs.

To inspect the filesystem UUID:

```bash
sudo blkid
```

To inspect the root filesystem currently mounted:

```bash
findmnt /
```

To inspect kernel boot parameters:

```bash
cat /proc/cmdline
```

These commands help establish whether the root filesystem specified by the bootloader matches the actual installed filesystem.

### Explicit Root Identification

Rather than relying entirely on automatic GPT root discovery, an explicit root filesystem identifier can be supplied in the boot entry.

For example:

```text
root=UUID=<ROOT_FILESYSTEM_UUID> rw
```

This makes the intended root filesystem explicit.

However, specifying the correct UUID alone does not guarantee successful booting.

The initramfs must also be capable of accessing the storage device and mounting the filesystem.

## 5. Investigating the Initramfs

The initramfs is an early userspace environment loaded during boot.

Its responsibilities can include:

- Initialising storage devices.
- Loading required kernel modules.
- Discovering the root filesystem.
- Handling encrypted or otherwise specialised root configurations.
- Mounting the root filesystem.
- Transferring execution to the installed operating system.

Our investigation therefore included the initramfs configuration and regeneration.

### Inspecting mkinitcpio

On Arch Linux, the traditional mkinitcpio configuration is located at:

```text
/etc/mkinitcpio.conf
```

Inspect it using:

```bash
cat /etc/mkinitcpio.conf
```

The `HOOKS` and `MODULES` settings are particularly relevant.

For example, a traditional busybox-based configuration may contain hooks such as:

```bash
HOOKS=(base udev autodetect microcode modconf kms keyboard keymap block filesystems fsck)
```

This is an illustrative configuration, not necessarily the exact configuration used during our recovery.

For a systemd-based initramfs, the corresponding hooks differ.

### Rebuilding the Initramfs

After correcting the configuration, regenerate the initramfs:

```bash
sudo mkinitcpio -P
```

This regenerates images for the configured mkinitcpio presets.

It does not reinstall the bootloader.

### Inspecting Initramfs Contents

A useful diagnostic is:

```bash
lsinitcpio /boot/initramfs-linux.img
```

This lists the contents of the initramfs image.

For a Btrfs root filesystem, the early boot environment must have the necessary filesystem support available.

NVMe support must likewise be available when the root filesystem is accessed.

This does not necessarily mean that every required driver must be explicitly listed in `MODULES`; support may be built into the kernel or included through the configured hooks.

## 6. Recovery Procedure

The recovery investigation focused on three areas:

1. Checking systemd-boot entries and root filesystem parameters.
2. Checking and rebuilding the initramfs.
3. Verifying the Btrfs root filesystem and partition mounting arrangement.

After correcting the boot configuration and regenerating the initramfs, the system successfully booted into Arch Linux.

However, we did not conclusively isolate which individual change resolved the original failure.

The successful recovery established that the resulting boot configuration was functional.

It did not prove that one specific missing module or boot parameter was the sole cause.

## 7. Verification After Successful Boot

Once Arch successfully booted, we verified that the operating system could access the root filesystem and launch KDE Plasma.

Useful diagnostics include:

### Inspect the current bootloader

```bash
bootctl status
```

### List boot entries

```bash
bootctl list
```

### Inspect the kernel command line

```bash
cat /proc/cmdline
```

### Inspect mounted filesystems

```bash
findmnt /
findmnt /boot
```

### Inspect partitions

```bash
lsblk -f
```

### Inspect boot-related kernel messages

```bash
journalctl -k -b --no-pager
```

### Inspect failed services

```bash
systemctl --failed
```

These commands help distinguish a successful kernel boot from a fully operational userspace environment.

## 8. A Separate Suspend/Resume Problem

After the initial installation had been recovered, a separate problem occurred when the Precision 5820 entered sleep.

The workstation failed to resume correctly and Btrfs reported storage I/O errors during the sleep-related incident.

Subsequent diagnostics established:

- The system could boot normally.
- The NVMe SSD was detected successfully.
- NVMe SMART overall health reported PASSED.
- NVMe media and data integrity errors were zero.
- The current Btrfs device error counters were zero.
- PCIe hotplug power-fault messages appeared during boot.
- The configured suspend mode was `deep`.

The suspend mode was identified using:

```bash
cat /sys/power/mem_sleep
```

The result was:

```text
s2idle [deep]
```

The brackets indicate the currently selected mode.

The leading hypothesis was a suspend/resume-related hardware, firmware or power-management problem.

However, the precise cause was not established.

### Workaround

Because reliable suspend was not essential for this desktop workstation, we chose to disable automatic sleep through KDE Plasma's power-management settings.

A stronger system-wide option is to mask the systemd sleep targets:

```bash
sudo systemctl mask \
    sleep.target \
    suspend.target \
    hibernate.target \
    hybrid-sleep.target \
    suspend-then-hibernate.target
```

This prevents normal systemd-managed sleep requests.

It does not repair any underlying hardware or filesystem problem.

The earlier Btrfs I/O errors should still be treated seriously, and important data should be backed up.

## 9. GRUB Versus systemd-boot

The original Arch bootstrap repository primarily documents GRUB.

The newer Precision 5820 installation uses systemd-boot.

Both remain valid bootloader choices.

| Feature | GRUB | systemd-boot |
|---|---|---|
| Firmware support | BIOS and UEFI | UEFI |
| Configuration | Generated or manually written GRUB configuration | Boot-entry files |
| Filesystem support | Broad filesystem support | Relies on UEFI-accessible boot files |
| Complexity | More features and configuration options | Relatively simple |
| Typical use | Complex and multiboot systems | Straightforward UEFI installations |

There is no need to remove GRUB support from the bootstrap repository.

Instead, systemd-boot can be documented as an alternative boot pathway.

## 10. Suggested Bootstrap Repository Improvements

The existing `Step4_bootloading` directory could be extended with a separate `systemdBoot.sh` script.

Suggested functions:

| Function | Purpose |
|---|---|
| `bootDiagnose` | Inspect firmware mode, partitions, bootloader and boot entries |
| `bootVerifyRoot` | Compare root filesystem UUIDs and kernel boot parameters |
| `bootVerifyInitramfs` | Inspect initramfs images and mkinitcpio configuration |
| `bootInstallSystemd` | Install systemd-boot after verifying the EFI System Partition |
| `bootShowStatus` | Display bootloader and kernel status |

These functions should follow the repository's existing conventions:

- Sourceable Bash functions.
- Comments explaining their purpose.
- Descriptive `echo` statements.
- Read-only diagnostics wherever possible.
- Explicit execution of configuration changes.
- No unnecessary automation.
- No AUR dependencies.

Bootloader installation functions should not run automatically when sourcing the script.

They should also verify the selected EFI System Partition and filesystem layout before modifying boot files.

## 11. Engineering Lessons

### 11.1 Identify the failing boot stage

A Linux boot involves multiple distinct stages.

A failure at one stage should not automatically be attributed to another.

For example, if systemd-boot successfully launches the kernel, reinstalling the bootloader may not address a root filesystem mounting problem.

### 11.2 Bootloader configuration and initramfs configuration are different

The bootloader determines which kernel and initramfs are launched and what parameters are supplied.

The initramfs prepares the environment needed to mount the root filesystem.

Both must be configured consistently.

### 11.3 Explicit configuration can improve diagnosability

An explicit root filesystem UUID makes it easier to inspect which filesystem the kernel is expected to mount.

However, explicit configuration must still be correct.

### 11.4 Preserve working configurations

Once the installation boots successfully, avoid changing multiple boot-related settings simultaneously.

A known working configuration provides a useful baseline for future troubleshooting.

### 11.5 Distinguish observations from hypotheses

The initial root mounting failure was observed.

The later successful boot was observed.

The exact cause of the initial failure was not conclusively established.

Likewise, the suspend-related NVMe/PCIe hypothesis remains an explanation requiring further evidence.

### 11.6 Human understanding is more important than automation

The purpose of the Arch bootstrap repository is not to replace existing installation tools.

Rather, it provides readable scripts and executable documentation that help users understand how Arch Linux works.

The user should understand the commands, select which operations to perform and verify their results.

## Conclusion

The Precision 5820 installation demonstrated the importance of understanding the complete Linux boot process.

The main debugging exercise involved systemd-boot, kernel parameters, initramfs generation and Btrfs root filesystem discovery.

The eventual recovery produced a working vanilla Arch installation.

The subsequent suspend/resume failure was a separate problem, managed operationally by avoiding system sleep.

The central lesson is:

**A successful boot depends on a consistent chain of firmware, bootloader, kernel, initramfs and filesystem configuration. Debugging should identify the failing stage before attempting repairs.**

This experience can be retained in the Arch bootstrap repository as practical documentation, supported by diagnostic Bash functions rather than a fully automated installer.

