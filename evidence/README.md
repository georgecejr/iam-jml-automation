# Evidence index

Console captures from the lab build on 14 December 2026. Read them in file order. The validation capture is the final check of the original ten assertions.

| File | What it shows |
|---|---|
| [environment/lab-capture-01.webp](environment/lab-capture-01.webp) | `APEX-DC01`, `cybergeorge.local`, and the initial DHCP lease `192.168.225.128` |
| [environment/lab-capture-02.webp](environment/lab-capture-02.webp) | Manual address `192.168.225.10/24` on `Ethernet0` |
| [environment/lab-capture-03.webp](environment/lab-capture-03.webp) | DNS set to `192.168.225.10` |
| [environment/lab-capture-04.webp](environment/lab-capture-04.webp) | Apex Technologies OU tree |
| [environment/lab-capture-05.webp](environment/lab-capture-05.webp) | Global security groups `GG_HR` through `GG_Security` |
| [joiner/lab-capture-06.webp](joiner/lab-capture-06.webp) | Five employees in their starting department OUs |
| [leaver/lab-capture-07.webp](leaver/lab-capture-07.webp) | `finally` typed at the prompt after the leaver had already finished, then the disabled-account query |
| [leaver/lab-capture-08.webp](leaver/lab-capture-08.webp) | `mchen` disabled in `OU=DisabledAccounts`; `GG_IT` lists `sjohnson` |
| [leaver/lab-capture-09.webp](leaver/lab-capture-09.webp) | Transcript file `Leaver-mchen-20261214-194347.txt` |
| [leaver/lab-capture-10.webp](leaver/lab-capture-10.webp) | Transcript success lines for disable, group removal, OU move, and completion |
| [validation/lab-capture-11.webp](validation/lab-capture-11.webp) | `Test-ApexIAM.ps1`: 10 passed, 0 failed |

The mover has no separate capture. Sarah Johnson's membership in `GG_IT` is visible in the leaver and validation captures. Her joiner capture still shows HR because it was taken first.

Capture 10 searches the transcript for `TERMINATION WORKFLOW FAILED` as well as the success strings. That failure text is present in the script source that was logged. The status lines from the run are the `SUCCESS` lines, followed by `Termination workflow completed.`
