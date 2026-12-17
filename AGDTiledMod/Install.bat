@echo off
setlocal enabledelayedexpansion

:: Módulos externos que debes instalar:
:: Pillow (para manejar imágenes PNG en muchos scripts)
:: numpy (para cálculos con matrices de píxeles y colores)
:: Compilador de MPAGD 10.7

	:: Titulo
		echo.
		call VersionMeiga
		echo	INSTALACION MEIGA %version_meiga%
		echo.

	:: Verificar si Tiled disponible (en PATH o en rutas estandar de Windows)
		where tiled.exe >nul 2>nul
		if %errorlevel% neq 0 (
			if exist "%ProgramFiles%\Tiled\tiled.exe" (
				set "PATH=%PATH%;%ProgramFiles%\Tiled"
			) else if exist "%ProgramFiles(x86)%\Tiled\tiled.exe" (
				set "PATH=%PATH%;%ProgramFiles(x86)%\Tiled"
			) else if exist "%LocalAppData%\Programs\Tiled\tiled.exe" (
				set "PATH=%PATH%;%LocalAppData%\Programs\Tiled"
			) else (
				echo Tiled no instalado o no encontrado. Abortando...
				pause
				exit /b 1
			)
		)


	:: Verificar si Python disponible
		where python >nul 2>nul
		if %errorlevel% neq 0 (
			echo Python no instalado o no en el PATH. Abortando...
			pause
			exit /b 1
		)

	echo Verificando Pillow instalado...
		python -c "import PIL" >nul 2>nul
		if %errorlevel% neq 0 (
			echo Pillow no encontrado. Instalando Pillow...
			python -m pip install pillow
		) else (
			echo Pillow ya instalado.
		)

	echo Verificando numpy instalado...
		python -c "import numpy" >nul 2>nul
		if %errorlevel% neq 0 (
			echo numpy no encontrado. Instalando numpy...
			python -m pip install numpy
		) else (
			echo numpy ya instalado.
		)

	echo Comprobaciones completadas.

:: Carpeta superior
	set "current=%CD%"
	for %%I in ("%current%\..") do set "parent=%%~fI"
	
:: Copia Comandos
	if exist ExtractAGD.bat copy ExtractAGD.bat ..\ExtractAGD.bat >nul
	if exist RunAGD.bat copy RunAGD.bat ..\RunAGD.bat >nul
	if exist NuevoAGD.bat copy NuevoAGD.bat ..\NuevoAGD.bat >nul
	if exist OpenProject.bat copy OpenProject.bat ..\OpenProject.bat >nul
	if exist Debugger.bat copy Debugger.bat ..\Debugger.bat >nul
:: Copia programas
	if exist OpenAGD.bat copy OpenAGD.bat ..\OpenAGD.bat >nul
	if exist UpdateAGD.bat copy UpdateAGD.bat ..\UpdateAGD.bat >nul
	if exist VersionMeiga.bat copy VersionMeiga.bat ..\VersionMeiga.bat >nul
	if exist UpdateProject.bat copy UpdateProject.bat ..\UpdateProject.bat >nul
	if exist GeneraProject.bat copy GeneraProject.bat ..\GeneraProject.bat >nul
	
:: MEIGA EXTRACTOR
		if exist "%parent%\*.lnk" del "%parent%\*.lnk"
	:: Ruta completa al acceso directo
		set "shortcut=%parent%\MEIGA EXTRACTOR.lnk"
		set "icon=%parent%\AGDTiledMod\MEIGA.ICO"
		set "target=%parent%\ExtractAGD.bat"

	call :CrearLink

:: MEIGA AGD COMPILADOR
	:: Ruta completa al acceso directo
		set "shortcut=%parent%\RUN AGD.lnk"
		set "icon=%parent%\AGDTiledMod\MEIGA_bn.ICO"
		set "target=%parent%\RunAGD.bat"

	call :CrearLink

:: MEIGA CREADOR
	:: Ruta completa al acceso directo
		set "shortcut=%parent%\MEIGA CREADOR.lnk"
		set "icon=%parent%\AGDTiledMod\MEIGA_bn.ICO"
		set "target=%parent%\NuevoAGD.bat"

	call :CrearLink

:: MEIGA EDITOR
	:: Ruta completa al acceso directo
		set "shortcut=%parent%\MEIGA EDITOR.lnk"
		set "icon=%parent%\AGDTiledMod\MEIGA_bn.ICO"
		set "target=%parent%\OpenProject.bat"

	call :CrearLink

:: MEIGA PROYECTO COMPILADOR
	:: Ruta completa al acceso directo
		set "shortcut=%parent%\MEIGA COMPILADOR.lnk"
		set "icon=%parent%\AGDTiledMod\MEIGA_bn.ICO"
		set "target=%parent%\GeneraProject.bat"

	call :CrearLink

:: MEIGA PROYECTO DEPURADOR
	:: Ruta completa al acceso directo
		set "shortcut=%parent%\MEIGA DEPURADOR.lnk"
		set "icon=%parent%\AGDTiledMod\MEIGA_bn.ICO"
		set "target=%parent%\Debugger.bat"

	call :CrearLink

:: Check Core
:: MEIGA usa el Compilador de MPAGD 10.7 es necesario isntalarlo previamente
	if not exist "..\Suite ZX\AGD\CompilerZX.exe" (
		:: Load Automático
			python encuentra_CompilerZX.py
		:: Instala Core
			call Compiler
			xcopy "!compiler_exe!" "..\Suite ZX\AGD\" /Y
	)

:: Actualizar siempre Suite ZX y UserRoutines en cualquier version
	if exist "Updates\Suite ZX" xcopy "Updates\Suite ZX" "..\Suite ZX" /E /I /Y >nul
	if exist "Updates\UserRoutines" xcopy "Updates\UserRoutines" "..\UserRoutines" /E /I /Y >nul
	
:Terminando
	echo.
	echo Instalacion en %parent% completa.
	echo Prueba ahora a ejecutar la nueva version
	pause
	EXIT
	GOTO:EOF

:CrearLink
	:: Crear acceso directo usando PowerShell
		powershell ^
		 $WshShell = New-Object -ComObject WScript.Shell; ^
		 $Shortcut = $WshShell.CreateShortcut('%shortcut%'); ^
		 $Shortcut.TargetPath = '%target%'; ^
		 $Shortcut.WorkingDirectory = '%parent%'; ^
		 $Shortcut.IconLocation = '%icon%'; ^
	 $Shortcut.Save()

GOTO:EOF
