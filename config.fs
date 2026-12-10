# Android 8-10 carried a built-in sbin/* rule (0750 root:shell).
# Android 11+ removed platform /sbin, but OrangeFox still stages runtime
# helpers there. Restore the legacy AOSP metadata through the supported
# TARGET_FS_CONFIG_GEN mechanism so mkbootfs does not fall back to 0644.
[sbin/*]
mode: 0750
user: AID_ROOT
group: AID_SHELL
caps: 0
