# Remote Pi Software

This folder contains the Raspberry Pi side of the BearWave remote node.

`app/` is the current Python application copied from the live remote Pi.

`scripts/` contains the boot-cycle and integration scripts:

- `bearwave_boot_cycle.sh` is launched by systemd at boot.
- `esp32_set_time.py` reads `TIME?` from the ESP32 and sets Linux UTC time.
- `js8_prepare.py` configures JS8Call over its TCP API.
- `esp32_shutdown_request.py` sends the fallback `SHUTDOWN` command.
- `prepare_radio.sh` checks QMX frequency and DIGI mode, updates mismatched settings and verifies the result before JS8Call opens CAT.
- `sstv_transmit_qmx.sh` switches the QMX to upper sideband with USB sound-card input, plays the SSTV WAV under CAT PTT, then releases PTT and restores `PKTLSB` for JS8Call.
- `stop_bearwave_cycle.sh` stops the service and sets a maintenance hold.

`config/radios/` contains the QDX and QMX profiles. QDX is the default and only QMX can enable SSTV. See the [remote-node installation guide](../README.md) for profile selection and the maintenance shortcut.

`systemd/` contains the service template for `/etc/systemd/system/bearwave-cycle.service`.

Install the Python dependencies into `/home/mark/bearwave/.venv`:

```bash
pip install -r remote-pi/requirements.txt
```

The SSTV path uses `Pillow` and `PySSTV`; ImageMagick `convert` is not required.
