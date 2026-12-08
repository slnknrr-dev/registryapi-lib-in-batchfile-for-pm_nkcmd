@if (@X)==(@Y) @end /* registry: registry values without reg.exe output. nkcmd package, JScript build, ABI 1..1
@rem nkcmd-features: get type exists ls set del
@if not defined NKCMD_VER (@echo registry - part of nkcmd. Install it with: nkcmd pm add registry>&2&@echo.>&2&@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~f0" registry --help 1>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -1&@goto :eof)
@set /a ".registry.bad=((NKCMD_VER-1)|(1-NKCMD_VER))>>31"
@if not "%.registry.bad%" == "0" (@set ".registry.bad="&@echo registry: needs nkcmd ABI 1, this nkcmd has ABI %NKCMD_VER%>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -5&@goto :eof)
@set ".registry.bad="
@if exist "%~dpn0.js" (@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~dpn0.js" %*) else (@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~f0" %*)
@goto :eof
*/
// Reads go through reg.exe and WScript.Shell in this process, not through WMI StdRegProv:
// WMI reads in the service, which does not see the caller's view of the registry (virtualized or sandboxed processes).
var A = WScript.Arguments, a = [], sh = new ActiveXObject("WScript.Shell");
var REG = sh.ExpandEnvironmentStrings("%WinDir%") + "\\System32\\reg.exe";
for (var i = 1; i < A.length; i++) a.push(A(i));
function say(s) { try { WScript.StdOut.WriteLine(s); } catch (e) { s = String(s); for (var j = 0; j < s.length; j++) { try { WScript.StdOut.Write(s.charAt(j)); } catch (x) { WScript.StdOut.Write("?"); } } WScript.StdOut.WriteLine(""); } }
function fail(s) { WScript.StdErr.WriteLine("registry: " + s); WScript.Quit(-1); }
function help() {
  say("registry - registry values without reg.exe output");
  say("  registry get <key> [value]          the data only; REG_MULTI_SZ one line per string; errorlevel = lines");
  say("  registry type <key> [value]         REG_SZ|REG_EXPAND_SZ|REG_BINARY|REG_DWORD|REG_MULTI_SZ|REG_QWORD; errorlevel 1|0");
  say("  registry exists <key> [value]       prints the key (or key\\value) when it exists; errorlevel 1|0");
  say("  registry ls <key>                   KEY <name> per subkey, then VALUE <type> <name>; errorlevel = lines");
  say("  registry set <key> <value> <data> [REG_SZ|REG_EXPAND_SZ|REG_DWORD]   OK|FAIL SET <key\\value>");
  say("  registry del <key> [value] [--recurse]                              OK|FAIL DEL <key[\\value]>");
  say("  key: HKCU|HKLM|HKCR|HKU|HKCC (or HKEY_...)\\path; value @ = the default value; set/del errorlevel = failures");
}
var ROOTS = { HKCR: "HKCR", HKEY_CLASSES_ROOT: "HKCR", HKCU: "HKCU", HKEY_CURRENT_USER: "HKCU", HKLM: "HKLM", HKEY_LOCAL_MACHINE: "HKLM", HKU: "HKU", HKEY_USERS: "HKU", HKCC: "HKCC", HKEY_CURRENT_CONFIG: "HKCC" };
function key(s) {
  var m = /^([A-Za-z_]+)(?:\\(.*))?$/.exec(s || "");
  if (!m || !ROOTS[m[1].toUpperCase()]) fail("not a registry key: " + s);
  var sub = (m[2] || "").replace(/\\+$/, "");
  return ROOTS[m[1].toUpperCase()] + (sub ? "\\" + sub : "");
}
// reg.exe <args>: { rc, lines }
function reg(args) {
  var x = sh.Exec('"' + REG + '" ' + args), out = x.StdOut.ReadAll();
  x.StdErr.ReadAll();
  while (x.Status == 0) WScript.Sleep(5);
  return { rc: x.ExitCode, lines: out.split(/\r?\n/) };
}
function q(s) { return '"' + s.replace(/"/g, '\\"') + '"'; }
var VLINE = /^    (.*?)    (REG_[A-Z_]+)(?:    (.*))?$/;
// the localized name reg.exe gives the default value ("(Default)"), or null
function defaultName(k) {
  var r = reg("query " + q(k) + " /ve");
  if (r.rc != 0) return null;
  for (var i = 0; i < r.lines.length; i++) { var m = VLINE.exec(r.lines[i]); if (m) return m[1]; }
  return null;
}
// type and raw text of one value, or null. "reg query /ve" also answers for an unset default
// value (with localized text), so the default value counts only when the plain listing shows it.
function query(k, v) {
  if (v == "") {
    var dn = defaultName(k), r = reg("query " + q(k));
    if (dn == null || r.rc != 0) return null;
    for (var i = 0; i < r.lines.length; i++) { var m = VLINE.exec(r.lines[i]); if (m && m[1] == dn) return { type: m[2], text: m[3] || "" }; }
    return null;
  }
  var r = reg("query " + q(k) + " /v " + q(v));
  if (r.rc != 0) return null;
  for (var i = 0; i < r.lines.length; i++) { var m = VLINE.exec(r.lines[i]); if (m) return { type: m[2], text: m[3] || "" }; }
  return null;
}
function hex(b) { var s = ""; for (var i = 0; i < b.length; i++) s += (b[i] < 16 ? "0" : "") + b[i].toString(16); return s; }
function read(k, v, t) {
  var path = k + "\\" + v;
  if (t.type == "REG_QWORD") { var n = parseInt(t.text, 16); return [n <= 9007199254740991 ? String(n) : t.text]; }
  var x = sh.RegRead(path);
  if (t.type == "REG_MULTI_SZ") return new VBArray(x).toArray();
  if (t.type == "REG_BINARY") return [hex(new VBArray(x).toArray())];
  if (t.type == "REG_DWORD") return [String(x >>> 0)];
  return [String(x)];
}
var rest = [], recurse = false;
for (var i = 0; i < a.length; i++) {
  if (a[i] == "--help" || a[i] == "-h" || a[i] == "/?" || a[i] == "-?") { help(); WScript.Quit(0); }
  if (a[i] == "--recurse") recurse = true;
  else if (a[i].substr(0, 2) == "--") fail("unknown option " + a[i]);
  else rest.push(a[i]);
}
if (!rest.length) fail("no command (see: nkcmd registry --help)");
var verb = rest.shift().toLowerCase(), k = key(rest[0]), v = rest[1] == null || rest[1] == "@" ? "" : rest[1];
var label = k + (rest.length > 1 ? "\\" + (v == "" ? "@" : v) : "");
if (verb == "get" || verb == "type") {
  var t = query(k, v);
  if (!t) WScript.Quit(0);
  if (verb == "type") { say(t.type); WScript.Quit(1); }
  var lines = read(k, v, t);
  for (var i = 0; i < lines.length; i++) say(lines[i]);
  WScript.Quit(lines.length);
}
if (verb == "exists") {
  var ok = rest.length > 1 ? query(k, v) != null : reg("query " + q(k)).rc == 0;
  if (ok) say(label);
  WScript.Quit(ok ? 1 : 0);
}
// subkeys and values of a key, or null. In "reg query <key>" the first HKEY_ line is the key itself.
function list(k) {
  var r = reg("query " + q(k)), keys = [], vals = [], self = false;
  if (r.rc != 0) return null;
  var dn = defaultName(k);
  for (var i = 0; i < r.lines.length; i++) {
    var l = r.lines[i], m = VLINE.exec(l);
    if (m) vals.push({ type: m[2], name: m[1] == dn ? "@" : m[1] });
    else if (/^HKEY_/i.test(l)) { if (self) keys.push(l.substr(l.lastIndexOf("\\") + 1)); self = true; }
  }
  keys.sort(function (x, y) { return x.toLowerCase() < y.toLowerCase() ? -1 : 1; });
  return { keys: keys, vals: vals };
}
if (verb == "ls") {
  var L = list(k), n = 0;
  if (!L) WScript.Quit(0);
  for (var i = 0; i < L.keys.length; i++) { say("KEY " + L.keys[i]); n++; }
  for (var i = 0; i < L.vals.length; i++) { say("VALUE " + L.vals[i].type + " " + L.vals[i].name); n++; }
  WScript.Quit(n);
}
if (verb == "set") {
  if (rest.length < 3) fail("set needs <key> <value> <data>");
  var ty = (rest[3] || "REG_SZ").toUpperCase(), data = rest[2];
  if (ty != "REG_SZ" && ty != "REG_EXPAND_SZ" && ty != "REG_DWORD") fail("set supports REG_SZ, REG_EXPAND_SZ and REG_DWORD");
  if (ty == "REG_DWORD") { if (!/^(0x[0-9a-f]+|\d+)$/i.test(data)) fail("not a number: " + data); data = parseInt(data); if (data > 2147483647) data -= 4294967296; }
  try { sh.RegWrite(k + "\\" + v, data, ty); say("OK SET " + label); WScript.Quit(0); }
  catch (e) { say("FAIL SET " + label + " " + (e.number == -2147024891 ? "ACCESS_DENIED" : "ERROR")); WScript.Quit(1); }
}
if (verb == "del") {
  if (rest.length > 1) {
    if (!query(k, v)) { say("FAIL DEL " + label + " NOTFOUND"); WScript.Quit(1); }
    var r = reg("delete " + q(k) + (v == "" ? " /ve" : " /v " + q(v)) + " /f");
  } else {
    var L = list(k);
    if (!L) { say("FAIL DEL " + label + " NOTFOUND"); WScript.Quit(1); }
    if (L.keys.length && !recurse) { say("FAIL DEL " + label + " NOT_EMPTY"); WScript.Quit(1); }
    var r = reg("delete " + q(k) + " /f");
  }
  if (r.rc == 0) { say("OK DEL " + label); WScript.Quit(0); }
  say("FAIL DEL " + label + " ERROR"); WScript.Quit(1);
}
fail("unknown command " + verb);
