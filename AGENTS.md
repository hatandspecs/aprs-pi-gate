# AGENTS.md — aprs-pi-gate

A two-way APRS iGate that transmits **only** messages addressed to a callsign
on a whitelist. It runs on a Raspberry Pi 3B+ (the pi-gate) driving a radio
through a Digirig Lite or a Digirig Zero HAT, or on a laptop in Docker.

This repository is exported from the author's working copy. Configurations
here are examples: `igate.conf`, `igate.test.conf` and `pi.conf` ship with the
placeholder `N0CALL`, which `deploy_igate.sh` refuses, so nothing goes on the
air until a licensee's call is set. The author's station study scripts and
station log are not part of this repository.

## Start here

| Read | For |
|---|---|
| `README.md` | What it is, and how to clone and build a pi-gate or run it under Docker |
| `docs/README.md` | Index of everything else |
| `docs/design/design-and-prototype.md` | Design doc: numbered requirements with status, faults found, open items |
| `docs/build/pi-gate-setup.md` | Building and deploying the Pi image, troubleshooting |
| `igate.conf` | Every setting, documented inline |

Secrets go in gitignored files copied from their examples: `igate.secrets`
(the APRS-IS passcode) and `pi.secrets` (the Pi password and WiFi). The
Digirig Zero vendor files are not in the repository:
`tools/fetch_digirig_zero.sh` downloads them into the gitignored `vendor/`
folder and checks them against a pinned checksum.

## Layout

- **Top level is only what builds and runs a gateway**: `deploy_igate.sh`,
  `build_pi_image.sh`, the `.conf` and `.example` files, `igate_web.py`,
  `igate_counts.py`, `igate-archive.sh`, `selftest_inject.py`, `Dockerfile`,
  `entrypoint.sh`, and `radios/`, `systemd-units/`, `udev/`, `web/`.
  **Do not move these.** A pi-gate's `/opt/aprs-igate` mirrors this layout and
  its systemd units name these paths, so a move breaks the next update.
- **`tests/`** holds the gateway's own tests; each sets `HERE` to the
  repository root.
- **`docs/`** never reaches a pi-gate. `build_pi_image.sh` and the update
  `rsync` in `docs/build/pi-gate-setup.md` exclude it.

The design doc separates **Specification** (what it must do) from **Findings**
(what was observed). Keep that separation when editing it.

## Commands

```
./deploy_igate.sh config      # resolved settings, with which layer set each
./deploy_igate.sh restart     # render direwolf.conf and restart
./deploy_igate.sh selftest    # end-to-end: inject, gate, transmit, acknowledge
./deploy_igate.sh reach       # which digipeaters repeat this station, from logs
./deploy_igate.sh monitor     # live packet flow
./igate-archive.sh            # daily archive + summary row; safe to run by hand
./igate_counts.py --day D LOG # exact per-UTC-day traffic counts; reads only

tests/test_archive.sh
tests/test_web_logging.py
tests/test_igate_counts.py
tests/test_ups_detect.py
tests/test_zero_profile.sh
```

`selftest` and `reach` transmit; run them only with the licensee's
permission. `igate-archive.sh` transmits nothing and restarts nothing.

## Things that cost a lot to rediscover

- **An empty field in `archive/daily-summary.tsv` means not measured, not
  zero.** Read the file by column name; the header has widened over time.
- **APRS-IS keeps the first copy of a packet and drops the rest**, so a
  neighboring iGate's heard-directly map moves down when this station
  improves. Compare a station against itself, before and after.
- **Linux raises RTS whenever a serial port is opened.** On a Digirig Zero,
  PTT is RTS on `/dev/ttySC0`, so any program that opens the port keys the
  radio.
- **The Digirig Zero cannot share the header with the UPS HAT.** The HAT's
  power-cut line is GPIO18, the Zero's I2S bit clock. Its card is
  `./build_pi_image.sh --variant zero`, 64-bit only.
- **`MemoryMax` is not enforced** on Raspberry Pi kernels, which boot with
  `cgroup_disable=memory`.

## Conventions

- `/dev/sdX` stays a placeholder in every flashing instruction.
- Test traffic uses the licensee's own callsign and SSIDs, never another
  operator's.
- No vendor code in the repository; the person building fetches it locally.
- Real phone numbers never appear in docs or logs committed here; examples
  use 555 numbers.
