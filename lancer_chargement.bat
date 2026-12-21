@echo off
REM ==========================================================================
REM  Projet ShopCam - lancement du chargement complet de DWH_ShopCam
REM  sans ouvrir Spoon (outil Kitchen de Pentaho Data Integration).
REM  A placer a la racine du projet : C:\TP_ShopCam\lancer_chargement.bat
REM  Le dossier d'installation de Pentaho est recherche automatiquement.
REM ==========================================================================

set PROJET=%~dp0
set PDI_HOME=

REM --- 1. Emplacements habituels de Pentaho
for %%D in (
  "C:\Pentaho\data-integration"
  "C:\Pentaho\design-tools\data-integration"
  "C:\pentaho\pdi-ce-10.2.0.0-222\data-integration"
  "C:\data-integration"
  "C:\Program Files\Pentaho\data-integration"
  "%USERPROFILE%\Pentaho\data-integration"
  "%USERPROFILE%\Downloads\data-integration"
  "%USERPROFILE%\Desktop\data-integration"
  "D:\Pentaho\data-integration"
  "D:\data-integration"
) do (
  if not defined PDI_HOME if exist "%%~D\Kitchen.bat" set "PDI_HOME=%%~D"
)

REM --- 2. Sinon, recherche sur les disques C: et D: (peut prendre une minute)
if not defined PDI_HOME (
  echo Recherche de Pentaho sur le disque, patientez...
  for /f "delims=" %%F in ('where /r C:\ Kitchen.bat 2^>nul') do if not defined PDI_HOME set "PDI_HOME=%%~dpF"
)
if not defined PDI_HOME if exist D:\ (
  for /f "delims=" %%F in ('where /r D:\ Kitchen.bat 2^>nul') do if not defined PDI_HOME set "PDI_HOME=%%~dpF"
)

if not defined PDI_HOME (
  echo.
  echo Pentaho introuvable. Tapez le chemin du dossier qui contient Spoon.bat
  set /p PDI_HOME=Chemin :
)

echo.
echo Pentaho trouve dans : %PDI_HOME%
echo Projet              : %PROJET%
echo Journal detaille    : %PROJET%logs\kitchen_chargement.log
echo.
echo Lancement du job JOB_Chargement_DWH_ShopCam ...
echo.

cd /d "%PDI_HOME%"
call Kitchen.bat /file:"%PROJET%jobs\JOB_Chargement_DWH_ShopCam.kjb" /level:Basic /logfile:"%PROJET%logs\kitchen_chargement.log"
set CODE=%ERRORLEVEL%

echo.
if "%CODE%"=="0" (
    echo === SUCCES : le chargement s'est termine sans erreur. ===
) else (
    echo === ECHEC : code retour %CODE%. Consulter logs\kitchen_chargement.log ===
)
echo.
pause
