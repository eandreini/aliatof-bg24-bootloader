# ALIATOF BG24 bootloaders

Both projects target the Silicon Labs MGM240SA22VNA and use Simplicity SDK 2025.6.3.

| Project | Update path | Initial programming |
| --- | --- | --- |
| [`bg24-storage.slcp`](bg24-storage.slcp) | Gecko Bootloader with a 512 KiB internal staging slot. The BG24 application writes the application GBL into that slot over BLE or LTE. | SWD with the application built for the storage layout. |
| [`apploader/bootloader-apploader-mgm240.slcp`](apploader/bootloader-apploader-mgm240.slcp) | Legacy Bluetooth AppLoader used by the existing factory test setup. AppLoader writes the application in place. | SWD with the corresponding factory application. |

## Build the storage bootloader

Use SLC CLI 6.0.23, GNU Arm 12.2.Rel1 and Simplicity Commander.

```bash
./build.sh build/storage
```

The script produces `bg24-storage-crc.s37` in the output directory. The
bootloader accepts unsigned GBLs with a valid CRC. To embed a verification
key for signed GBLs as well, set `BG24_SIGNING_KEY` to the local P-256 key
path and use OpenSSL and Python 3. Machine-specific tool paths can be set
using `SILABS_SDK_PATH`, `SILABS_STUDIO_ROOT`, `SLC_CLI`, `SILABS_GCC_ROOT`,
`SILABS_COMMANDER` and `OPENSSL_BIN`.
The layout places the application at `0x08006000` and slot 0 at
`0x080E0000–0x0815FFFF`. Use the matching application build with `ALIATOF_BG24_STAGED_OTA=ON`.

## Build the factory AppLoader

Open `apploader/bootloader-apploader-mgm240.slcp` in Simplicity Studio and select
SDK 2025.6.3. Generate and build the project. Its `.slpb` produces
`artifact/bootloader-apploader-mgm240-crc.s37` for the factory programmer.
