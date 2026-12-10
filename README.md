# registry: registry values without reg.exe output for nkcmd

| field | value |
|---|---|
| kind | package |
| name | registry |
| version | 0.1.0 |
| category | system |
| builds | js ps |
| abi | 1 |

Reads and writes registry values and prints only the data: no `reg query` headers to strip, no localized words, one line per string of a `REG_MULTI_SZ`. A package for [nkcmd](https://github.com/slnknrr-dev/nkcmd-cli-in-batchfile-for-sysadmin), the command set for Windows in one batch file: it does nothing on its own, run it through `nkcmd`. Builds: JScript, PowerShell. nkcmd runs the faster build first and passes a command it lacks to the other one; `--help` comes from the build with more features (`nkcmd pm ls` shows them). `NKCMD_HOST=js` or `NKCMD_HOST=ps` puts that build first.

## Install

```bat
nkcmd pm add registry
```

From a local file instead of the index: `nkcmd pm add registry.nkpkg` (built by `build.cmd` or downloaded from the releases).

## Use

```
nkcmd registry get <key> [value]        the data only; REG_MULTI_SZ one line per string; errorlevel = lines
nkcmd registry type <key> [value]       REG_SZ|REG_EXPAND_SZ|REG_BINARY|REG_DWORD|REG_MULTI_SZ|REG_QWORD; errorlevel 1|0
nkcmd registry exists <key> [value]     prints the key (or key\value) when it exists; errorlevel 1|0
nkcmd registry ls <key>                 KEY <name> per subkey, then VALUE <type> <name>; errorlevel = lines
nkcmd registry set <key> <value> <data> [REG_SZ|REG_EXPAND_SZ|REG_DWORD]   OK|FAIL SET <key\value>
nkcmd registry del <key> [value] [--recurse]                              OK|FAIL DEL <key[\value]>

key: HKCU|HKLM|HKCR|HKU|HKCC (or HKEY_...)\path. The value @ is the default value.
```

```bat
for /f "delims=" %%v in ('nkcmd registry get "HKCU\Control Panel\International" sShortDate') do set "fmt=%%v"
```

`REG_BINARY` is printed as hex, `REG_DWORD` as an unsigned decimal number. `REG_EXPAND_SZ` is printed with its variables expanded. `del` of a key with subkeys needs `--recurse`. `set` and `del` return the number of failures; writing to `HKLM` needs an elevated prompt (`FAIL ... ACCESS_DENIED`).

From another batch file, call it with `call nkcmd registry ...`. `for /f` reads the output but loses the errorlevel; read the errorlevel from a direct `call`. An errorlevel below zero is an error of nkcmd or of the call: -1 bad arguments, -5 not supported by this Windows.

## Build and test

```bat
build.cmd                 :: dist\registry.nkpkg from every src\registry.<host>.bat; version from the table above
tests\test-registry.cmd      :: errorlevel = failed checks
```

Both use `nkcmd.cmd` from the `NKCMD` variable or from the nkcmd repository next to this one.

## Release

`.github/workflows/release.yml` tests and builds on every push to `main`. When the version in the table above has no release yet, it creates `v<version>` with `registry.nkpkg` and `SHA256SUMS` and tells the nkcmd index (optional secret `NKCMD_DISPATCH_TOKEN`; without it the index finds the release within 15 minutes). The repository carries the topic `nkcmd-package`.

## License

MIT, see [LICENSE](LICENSE).
