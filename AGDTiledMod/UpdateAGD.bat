@echo off
	REM Uso: UpdateAGD <version MEIGA>

:: ==========================================================
:: 1. COMPROBAR Y DESCARGAR ACTUALIZACION DESDE GITHUB
:: ==========================================================
	set "GITHUB_USER=rahamon"
	set "GITHUB_REPO=MEIGA"
	set "BRANCH=main"

	set "URL_VERSION=https://raw.githubusercontent.com/rahamon/MEIGA/refs/heads/main/AGDTiledMod/VersionMeiga.bat"
	set "URL_ZIP=https://github.com/rahamon/MEIGA/archive/refs/heads/main.zip"

	if exist "AGDTiledMod\VersionMeiga.bat" (
		call "AGDTiledMod\VersionMeiga.bat"
		set /a local_mod_ver=!version_meiga!
	) else (
		set /a local_mod_ver=0
	)

	curl -s -L "%URL_VERSION%" -o "%TEMP%\VersionRemota.bat"
	if exist "%TEMP%\VersionRemota.bat" (
		findstr /C:"version_meiga=" "%TEMP%\VersionRemota.bat" >nul
		if !errorlevel! equ 0 (
			call "%TEMP%\VersionRemota.bat"
			set /a remote_ver=!version_meiga!

			if !remote_ver! GTR !local_mod_ver! (
				echo Nueva version !remote_ver! encontrada en GitHub ^(actual: !local_mod_ver!^).
				echo Descargando actualizacion...
				curl -s -L "%URL_ZIP%" -o "%TEMP%\meiga_update.zip"

				if exist "%TEMP%\meiga_update.zip" (
					echo Descomprimiendo archivos...
					if exist "%TEMP%\meiga_extract" rmdir /S /Q "%TEMP%\meiga_extract"
					mkdir "%TEMP%\meiga_extract"
					tar -xf "%TEMP%\meiga_update.zip" -C "%TEMP%\meiga_extract"
		
					:: Evitar pisar el UpdateAGD.bat que se esta ejecutando en la raiz
					echo \MEIGA-main\UpdateAGD.bat> "%TEMP%\excluir_meiga.txt"
					xcopy "%TEMP%\meiga_extract\%GITHUB_REPO%-%BRANCH%\*" "%cd%\" /E /I /Y /R /H /EXCLUDE:%TEMP%\excluir_meiga.txt >nul
					if exist "%TEMP%\excluir_meiga.txt" del "%TEMP%\excluir_meiga.txt"
					echo Archivos descargados correctamente.
				)
			)
		)
	)

	if exist "%TEMP%\VersionRemota.bat" del "%TEMP%\VersionRemota.bat"
	if exist "%TEMP%\meiga_update.zip" del "%TEMP%\meiga_update.zip"
	if exist "%TEMP%\meiga_extract" rmdir /S /Q "%TEMP%\meiga_extract"
:: ==========================================================
:: 2. LEER VERSION MAESTRA Y VERSION RAIZ
:: ==========================================================
	set "vm=0"
	if exist "AGDTiledMod\VersionMeiga.bat" call "AGDTiledMod\VersionMeiga.bat"
	set /a vm=%version_meiga%

	echo Actualizando version %vm%
	if "%vm%" == "0" exit

	set "lv=0"
	if exist VersionMeiga.bat call VersionMeiga
	set /a lv=%version_meiga%

	if %lv% EQU %vm% (
		set instalando=0
		echo La version ya esta actualizada a %vm%.
	) else (
		goto :ActualizaAGD
	)

	GOTO:EOF

:ActualizaAGD
	echo Version diferente detectada: actual !lv! , nueva !vm!
	echo Ejecutando actualizaciones

	if !lv! leq 7 (
		echo Actualizando para MEIGA AGD 8
		cd /d "%meiga_dir%"
		xcopy "AGDTiledMod\Updates\Suite ZX" "Suite ZX" /E /I /Y >nul
		xcopy "AGDTiledMod\Updates\UserRoutines" "UserRoutines" /E /I /Y >nul
		if errorlevel 1 exit /b 1
	)
		
	echo Necesaria Instalacion de MEIGA !vm!
	set instalando=1
	cd AGDTiledMod
	start "MEIGA INSTALADOR" cmd /k Install.bat
	cd /d "%meiga_dir%"
		
	GOTO:EOF
