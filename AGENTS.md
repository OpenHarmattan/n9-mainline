# Instructions for AI agents

Mainline Linux and Debian 13 on the Nokia N9 (RM-696). There is one test phone, it is hard to replace, and
this repository is public.

**Read [docs/HANDOFF.md](docs/HANDOFF.md) first:** current state, next steps, safety rules. Before working on
one part of the phone, read its file in [docs/hardware/](docs/hardware/README.md), as many ideas were already
tried.

## Never

- Flash anything, or write to the phone's OneNAND or eMMC. Kernels are only booted into RAM.
- Send an SMS, place a call or use mobile data without asking the owner. The SIM is prepaid.
- Run long tests, or full-volume sound, without the owner's agreement.
- Commit firmware, backups, calibration, raw phone logs, Bluetooth addresses, SIM data or passwords.
  `phone-data/`, `backups/`, `firmware/`, `external/` and `build/` are ignored by git for this reason.
- Delete `backups/`, `firmware/`, `phone-data/`, `build/hw/`, `build/keys/` or `external/linux`. They cannot be
  recreated.
- Add `Signed-off-by` or send patches upstream. Only the owner does that.

## Layout

- `kernel/patches/`: the patch series on top of the tag in `kernel/BASE`. Generated from the kernel tree in
  `external/linux`, so edit the tree and export again (commands in the handoff). `LOCAL` patches stay last.
- `kernel/n9.config`: options added to `omap2plus_defconfig`.
- `initramfs/`: the rescue system. `rootfs/`: files and programs added to Debian.
- `scripts/`: build, boot and test scripts. Each explains its use at the top; read that before running it.
- `docker/`: build containers. `tools/`: a small test program for the phone.
- `host/`: setup for the PC. Ask before changing the owner's PC.

## Build and test

```sh
scripts/dev.sh scripts/build-kernel.sh                              # kernel, modules, initramfs (Docker)
for t in scripts/test_*.py; do python3 -I "$t" || echo "FAILED $t"; done   # tests on the PC
sh scripts/test_led.sh
make -C scripts/callaudio-host test                                 # after scripts/build-callaudio.sh
scripts/dev.sh scripts/kunit-n9.sh                                  # vibrator KUnit tests
```

`scripts/test_*.py` run on the PC. Scripts named `*-test.sh` talk to the phone and need the owner present.

## Working style

- The owner decides on merges, pushes and what to work on next.
- Work on a branch such as `n9-gpu` and merge into `main` when it works.
- Claim only what was measured. Write down the kernel version, the log folder and what was not tested.
- After a session, update `docs/HANDOFF.md` (keep it short), put findings in `docs/hardware/`, and add decisions
  to `docs/decisions.md`.
- Kernel changes follow upstream style: small patches, `checkpatch`, and no new `dtbs_check` warnings. Credit
  people whose findings or code a patch builds on.
- Shell scripts are POSIX `sh` unless they say otherwise, and should pass ShellCheck.
