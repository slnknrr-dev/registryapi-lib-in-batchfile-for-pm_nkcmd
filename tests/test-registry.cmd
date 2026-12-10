@rem registry tests through nkcmd. Usage: tests\test-registry.cmd   (errorlevel = number of failed checks)
@rem Works on a temporary copy of nkcmd.cmd with its own LOCALAPPDATA.
@setlocal
@set "NK=%NKCMD%"
@if not defined NK set "NK=%~dp0..\..\..\nkcmd-cli-in-batchfile-for-sysadmin\main\nkcmd.cmd"
@set "T=%TEMP%\registry-test-%RANDOM%%RANDOM%"
@mkdir "%T%\lad"
@set "LOCALAPPDATA=%T%\lad"
@copy /y "%NK%" "%T%\nkcmd.cmd" >NUL
@set "N=%T%\nkcmd.cmd"
@set /a "FAILS=0, CHECKS=0"
@call "%~dp0..\build.cmd" >NUL
@call :rc 0 "build"
@call "%N%" pm add "%~dp0..\dist\registry.nkpkg" >NUL
@call :rc 0 "pm add"
@rem every check runs once per build: NKCMD_HOST puts that build first, and a command it lacks (-9) still reaches the other
@for %%H in (js ps) do @call :suite %%H
@set "NKCMD_HOST="
@echo # %CHECKS% checks, %FAILS% failed
@rmdir /s /q "%T%" 2>NUL
@endlocal&@exit /b %FAILS%

:suite
@set "NKCMD_HOST=%~1"
@echo # build: %~1
@call "%N%" pm ls >"%T%\o.txt"
@call :has "+%~1 " "the %~1 build is installed"
@call "%N%" registry --help >"%T%\o.txt"
@call :rc 0 "--help"
@call :first "registry - registry values without reg.exe output" "--help: first line"
@call "%N%" registry --no-such-option >NUL 2>NUL
@call :rc -1 "unknown option: -1"

@set "K=HKCU\Software\nkcmd-test-%RANDOM%"
@call "%N%" registry exists "%K%" >"%T%\o.txt"
@call :rc 0 "exists: a missing key"
@call "%N%" registry set "%K%\sub key" "my value" "hello world" >"%T%\o.txt"
@call :rc 0 "set: 0 failures"
@call :first "OK SET %K%\sub key\my value" "set: line"
@call "%N%" registry get "%K%\sub key" "my value" >"%T%\o.txt"
@call :rc 1 "get: one line"
@call :first "hello world" "get: only the data"
@call "%N%" registry type "%K%\sub key" "my value" >"%T%\o.txt"
@call :first "REG_SZ" "type"
@call "%N%" registry set "%K%" n 4294967295 REG_DWORD >NUL
@call "%N%" registry get "%K%" n >"%T%\o.txt"
@call :first "4294967295" "REG_DWORD is unsigned"
@call "%N%" registry set "%K%" @ dflt >NUL
@call "%N%" registry get "%K%" >"%T%\o.txt"
@call :first "dflt" "the default value"
@"%WinDir%\System32\reg.exe" add "%K%" /v multi /t REG_MULTI_SZ /d "one\0two words" /f >NUL
@call "%N%" registry get "%K%" multi >"%T%\o.txt"
@call :rc 2 "REG_MULTI_SZ: one line per string"
@call :has "two words" "REG_MULTI_SZ: second string"
@call "%N%" registry ls "%K%" >"%T%\o.txt"
@call :rc 4 "ls: one key and three values"
@call :first "KEY sub key" "ls: keys first"
@call :has "VALUE REG_DWORD n" "ls: value line"
@call "%N%" registry exists "%K%" n >"%T%\o.txt"
@call :rc 1 "exists: a value"
@call "%N%" registry del "%K%" n >"%T%\o.txt"
@call :first "OK DEL %K%\n" "del: a value"
@call "%N%" registry del "%K%" >"%T%\o.txt"
@call :first "FAIL DEL %K% NOT_EMPTY" "del: a key with subkeys needs --recurse"
@call "%N%" registry del "%K%" --recurse >"%T%\o.txt"
@call :rc 0 "del --recurse: 0 failures"
@call "%N%" registry exists "%K%" >"%T%\o.txt"
@call :rc 0 "the key is gone"
@call "%N%" registry set "%K%" nodefault x >NUL
@call "%N%" registry get "%K%" >"%T%\o.txt"
@call :rc 0 "an unset default value is not reported"
@call :lines 0 "an unset default value prints nothing"
@call "%N%" registry del "%K%" --recurse >NUL
@call "%N%" registry get NOPE\x >NUL 2>NUL
@call :rc -1 "a bad root: -1"

@goto :eof

:rc
@set "GOT=%ERRORLEVEL%"
@if "%GOT%" == "%~1" (@call :ok "%~2") else (@call :fail "%~2 (errorlevel %GOT%)")
@goto :eof

:first
@set "GOT="
@set /p GOT=<"%T%\o.txt"
@if "%GOT%" == "%~1" (@call :ok "%~2") else (@call :fail "%~2 (got: %GOT%)")
@goto :eof

:lines
@for /f %%C in ('@type "%T%\o.txt" ^| "%WinDir%\System32\find.exe" /c /v ""') do @set "GOT=%%C"
@if "%GOT%" == "%~1" (@call :ok "%~2") else (@call :fail "%~2 (lines: %GOT%)")
@goto :eof

:has
@"%WinDir%\System32\findstr.exe" /l /c:"%~1" "%T%\o.txt" >NUL && (@call :ok "%~2") || (@call :fail "%~2")
@goto :eof

:ok
@set /a "CHECKS+=1"
@echo ok %CHECKS% - [%NKCMD_HOST%] %~1
@goto :eof

:fail
@set /a "CHECKS+=1, FAILS+=1"
@echo not ok %CHECKS% - [%NKCMD_HOST%] %~1
@goto :eof
