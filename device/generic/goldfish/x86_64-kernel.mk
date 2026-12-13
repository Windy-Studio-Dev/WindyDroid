TARGET_KERNEL_USE ?= 5.10

KERNEL_MODULES_PATH := kernel/prebuilts/common-modules/virtual-device/$(TARGET_KERNEL_USE)/x86-64

# EasyDroid: crosvm provides no goldfish devices at all (no /dev/goldfish_pipe,
# no goldfish_sync, no goldfish_address_space), so these out-of-tree modules have
# nothing to bind to. Loading them anyway is what corrupts the kernel's VMA
# bookkeeping: the guest panics in __rb_insert_augmented / copy_page_range /
# __put_anon_vma ("BUG: non-zero pgtables_bytes on freeing mm") a few seconds
# into boot, which is why SurfaceFlinger never got a frame on screen.
#
# intel_pstate.ko MUST be excluded: it reads MSR 0x1ad (turbo pstate ratio) in
# core_get_turbo_pstate(), which WHPX does not emulate. The unchecked MSR access
# faults and panics the guest ~11s into boot ("Kernel panic - not syncing: Fatal
# exception" right after intel_pstate_init). It also gives us nothing: the
# guest's cpufreq is irrelevant under a hypervisor.
#
# goldfish_address_space.ko MUST stay: it provides /dev/goldfish_address_space,
# the Address Space Graphics device that gfxstream's Vulkan/GLES encoder needs.
# Without it every createVirtioGpuAddressSpaceStream ping stalls on EBUSY.
KERNEL_MODULES_EXCLUDE := \
    $(KERNEL_MODULES_PATH)/virt_wifi.ko \
    $(KERNEL_MODULES_PATH)/virt_wifi_sim.ko \
    $(KERNEL_MODULES_PATH)/goldfish_pipe.ko \
    $(KERNEL_MODULES_PATH)/goldfish_sync.ko \
    $(KERNEL_MODULES_PATH)/goldfish_battery.ko \
    $(KERNEL_MODULES_PATH)/intel_pstate.ko

BOARD_VENDOR_RAMDISK_KERNEL_MODULES += \
    $(filter-out $(KERNEL_MODULES_EXCLUDE), $(wildcard $(KERNEL_MODULES_PATH)/*.ko))

EMULATOR_KERNEL_FILE := kernel/prebuilts/$(TARGET_KERNEL_USE)/x86_64/kernel-$(TARGET_KERNEL_USE)
