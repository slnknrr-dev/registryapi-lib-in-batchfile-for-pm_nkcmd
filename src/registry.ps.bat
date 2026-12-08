@rem registry: registry values without reg.exe output. nkcmd package, PowerShell build, ABI 1..1
@rem nkcmd-features: get type exists ls set del
@if not defined NKCMD_VER (@echo registry - part of nkcmd. Install it with: nkcmd pm add registry, then: nkcmd registry --help>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -1&@goto :eof)
@set /a ".registry.bad=((NKCMD_VER-1)|(1-NKCMD_VER))>>31"
@if not "%.registry.bad%" == "0" (@set ".registry.bad="&@echo registry: needs nkcmd ABI 1, this nkcmd has ABI %NKCMD_VER%>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -5&@goto :eof)
@set ".registry.bad="&@set "NK_SELF=%~f0"&@set NK_ARGS=%*
@"%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:NK_SELF);iex $t.Substring($t.IndexOf('#PS'+'-BEGIN'))"
@rem the main script is a .cmd, so "set" clears the errorlevel even in this .bat: give it back in the same line
@set "NK_SELF="&@set "NK_ARGS="&@"%WinDir%\System32\cmd.exe" /D /C exit /b %ERRORLEVEL%
@goto :eof
#PS-BEGIN
$ErrorActionPreference = 'Stop'
$PKG = 'registry'
# PowerShell 2.0 compatible. Exit codes with "exit N" (also from functions); [Environment]::Exit costs seconds.
function Say([string]$s) { [Console]::Out.WriteLine($s) }
function Warn([string]$s) { [Console]::Error.WriteLine("${PKG}: $s") }
function Fail([string]$s) { Warn $s; exit -1 }
function IsHelp([string]$x) { $x -eq '--help' -or $x -eq '-h' -or $x -eq '/?' -or $x -eq '-?' }
$argv = @(); foreach ($m in [regex]::Matches([string]$env:NK_ARGS, '"([^"]*)"|(\S+)')) { if ($m.Groups[1].Success) { $argv += $m.Groups[1].Value } else { $argv += $m.Groups[2].Value } }
$CMD = ''; if ($argv.Count) { $CMD = $argv[0] }
$a = @($argv | Select-Object -Skip 1)
# native code is compiled once into %LOCALAPPDATA%\nkcmd.cli\native, named by a hash of its source
function Use-Native([string]$code, [string]$type) {
  if ($type -as [type]) { return }
  $dir = Join-Path $env:LOCALAPPDATA 'nkcmd.cli\native'
  $sha = [BitConverter]::ToString([Security.Cryptography.SHA1]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($code))).Replace('-', '').Substring(0, 16)
  $dll = Join-Path $dir "$PKG-$sha.dll"
  if (-not (Test-Path $dll)) {
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory $dir | Out-Null }
    $tmp = "$dll.$PID.tmp"
    Add-Type -TypeDefinition $code -OutputAssembly $tmp -OutputType Library
    try { Move-Item $tmp $dll -Force } catch { $dll = $tmp }
  }
  if (-not ($type -as [type])) { Add-Type -Path $dll }
}
function Help {
  Say 'registry - registry values without reg.exe output'
  Say '  registry get <key> [value]          the data only; REG_MULTI_SZ one line per string; errorlevel = lines'
  Say '  registry type <key> [value]         REG_SZ|REG_EXPAND_SZ|REG_BINARY|REG_DWORD|REG_MULTI_SZ|REG_QWORD; errorlevel 1|0'
  Say '  registry exists <key> [value]       prints the key (or key\value) when it exists; errorlevel 1|0'
  Say '  registry ls <key>                   KEY <name> per subkey, then VALUE <type> <name>; errorlevel = lines'
  Say '  registry set <key> <value> <data> [REG_SZ|REG_EXPAND_SZ|REG_DWORD]   OK|FAIL SET <key\value>'
  Say '  registry del <key> [value] [--recurse]                              OK|FAIL DEL <key[\value]>'
  Say '  key: HKCU|HKLM|HKCR|HKU|HKCC (or HKEY_...)\path; value @ = the default value; set/del errorlevel = failures'
}
$ROOTS = @{ 'HKCR' = 'HKCR'; 'HKEY_CLASSES_ROOT' = 'HKCR'; 'HKCU' = 'HKCU'; 'HKEY_CURRENT_USER' = 'HKCU'; 'HKLM' = 'HKLM'; 'HKEY_LOCAL_MACHINE' = 'HKLM'; 'HKU' = 'HKU'; 'HKEY_USERS' = 'HKU'; 'HKCC' = 'HKCC'; 'HKEY_CURRENT_CONFIG' = 'HKCC' }
$HIVES = @{ 'HKCR' = [Microsoft.Win32.Registry]::ClassesRoot; 'HKCU' = [Microsoft.Win32.Registry]::CurrentUser; 'HKLM' = [Microsoft.Win32.Registry]::LocalMachine; 'HKU' = [Microsoft.Win32.Registry]::Users; 'HKCC' = [Microsoft.Win32.Registry]::CurrentConfig }
$KINDS = @{ 'String' = 'REG_SZ'; 'ExpandString' = 'REG_EXPAND_SZ'; 'Binary' = 'REG_BINARY'; 'DWord' = 'REG_DWORD'; 'MultiString' = 'REG_MULTI_SZ'; 'QWord' = 'REG_QWORD' }
$recurse = $false; $rest = @()
foreach ($x in $a) {
  if (IsHelp $x) { Help; exit 0 }
  if ($x -eq '--recurse') { $recurse = $true; continue }
  if ($x.StartsWith('--')) { Fail "unknown option $x" }
  $rest += $x
}
if (-not $rest.Count) { Fail 'no command (see: nkcmd registry --help)' }
$verb = $rest[0].ToLower()
$km = [regex]::Match([string]$rest[1], '^([A-Za-z_]+)(?:\\(.*))?$')
if (-not $km.Success -or -not $ROOTS.ContainsKey($km.Groups[1].Value.ToUpper())) { Fail "not a registry key: $($rest[1])" }
$root = $ROOTS[$km.Groups[1].Value.ToUpper()]; $sub = $km.Groups[2].Value.TrimEnd('\')
$keyText = $root; if ($sub) { $keyText = "$root\$sub" }
$vname = ''; if ($rest.Count -gt 2 -and $rest[2] -ne '@') { $vname = $rest[2] }
$label = $keyText; if ($rest.Count -gt 2) { if ($vname -eq '') { $label += '\@' } else { $label += "\$vname" } }
function OpenKey([bool]$write) { if ($sub) { $HIVES[$root].OpenSubKey($sub, $write) } else { $HIVES[$root] } }
function HasValue($k, $v) { if (-not $k) { return $false }; foreach ($x in $k.GetValueNames()) { if ($x -eq $v) { return $true } }; return $false }
function U32($i) { [BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$i), 0) }
switch ($verb) {
  { $_ -eq 'get' -or $_ -eq 'type' } {
    $k = OpenKey $false
    if (-not (HasValue $k $vname)) { exit 0 }
    $kind = $KINDS[[string]$k.GetValueKind($vname)]
    if ($verb -eq 'type') { Say $kind; exit 1 }
    $v = $k.GetValue($vname)
    switch ($kind) {
      'REG_MULTI_SZ' { foreach ($s in $v) { Say $s }; exit @($v).Count }
      'REG_BINARY' { Say (([BitConverter]::ToString([byte[]]$v)) -replace '-', '').ToLower(); exit 1 }
      'REG_DWORD' { Say (U32 $v); exit 1 }
      'REG_QWORD' { Say ([BitConverter]::ToUInt64([BitConverter]::GetBytes([int64]$v), 0)); exit 1 }
      default { Say $v; exit 1 }
    }
  }
  'exists' {
    $k = OpenKey $false
    if ($rest.Count -gt 2) { $ok = HasValue $k $vname } else { $ok = $k -ne $null }
    if ($ok) { Say $label; exit 1 }; exit 0
  }
  'ls' {
    $k = OpenKey $false; if (-not $k) { exit 0 }
    $n = 0
    foreach ($s in @($k.GetSubKeyNames() | Sort-Object)) { Say "KEY $s"; $n++ }
    foreach ($v in $k.GetValueNames()) { $nm = $v; if ($nm -eq '') { $nm = '@' }; Say ("VALUE {0} {1}" -f $KINDS[[string]$k.GetValueKind($v)], $nm); $n++ }
    exit $n
  }
  'set' {
    if ($rest.Count -lt 4) { Fail 'set needs <key> <value> <data>' }
    $ty = 'REG_SZ'; if ($rest.Count -gt 4) { $ty = $rest[4].ToUpper() }
    $data = $rest[3]
    switch ($ty) {
      'REG_SZ' { $kind = 'String' }
      'REG_EXPAND_SZ' { $kind = 'ExpandString' }
      'REG_DWORD' {
        $kind = 'DWord'
        if ($data -match '^0x[0-9a-f]+$') { $u = [Convert]::ToUInt32($data.Substring(2), 16) } elseif ($data -match '^\d+$') { $u = [uint32]$data } else { Fail "not a number: $data" }
        $data = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$u), 0)
      }
      default { Fail 'set supports REG_SZ, REG_EXPAND_SZ and REG_DWORD' }
    }
    try { $k = $HIVES[$root].CreateSubKey($sub); $k.SetValue($vname, $data, $kind); $k.Close(); Say "OK SET $label"; exit 0 }
    catch [UnauthorizedAccessException] { Say "FAIL SET $label ACCESS_DENIED"; exit 1 }
    catch [Security.SecurityException] { Say "FAIL SET $label ACCESS_DENIED"; exit 1 }
    catch { Say "FAIL SET $label ERROR"; exit 1 }
  }
  'del' {
    try {
      if ($rest.Count -gt 2) {
        $k = OpenKey $true
        if (-not (HasValue $k $vname)) { Say "FAIL DEL $label NOTFOUND"; exit 1 }
        $k.DeleteValue($vname)
      } else {
        $k = OpenKey $false
        if (-not $k -or -not $sub) { Say "FAIL DEL $label NOTFOUND"; exit 1 }
        if ($k.SubKeyCount -and -not $recurse) { Say "FAIL DEL $label NOT_EMPTY"; exit 1 }
        $k.Close(); $HIVES[$root].DeleteSubKeyTree($sub)
      }
      Say "OK DEL $label"; exit 0
    }
    catch [UnauthorizedAccessException] { Say "FAIL DEL $label ACCESS_DENIED"; exit 1 }
    catch [Security.SecurityException] { Say "FAIL DEL $label ACCESS_DENIED"; exit 1 }
    catch { Say "FAIL DEL $label ERROR"; exit 1 }
  }
  default { Fail "unknown command $verb" }
}
