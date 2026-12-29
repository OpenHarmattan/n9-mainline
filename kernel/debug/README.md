# Debug patches

For hunting bugs only. Never part of `kernel/patches/` and never sent upstream.

- `l3-sdma-dump.patch`: names the SDMA channel behind an L3 bus error. `scripts/build-dbg.sh` applies it.
  Written for the OBEX-push crash, see [Bluetooth](../../docs/hardware/bluetooth.md).
- `wlcore-first-join.patch`: the experiment behind patch 0038, used by `scripts/wifi-test.sh`. Made for
  kernel v31. It does not apply to v50, which has the finished fix. See [Wi-Fi](../../docs/hardware/wifi.md).
