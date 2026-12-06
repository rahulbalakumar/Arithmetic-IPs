@echo off
rem program.bat : loads a compiled .sof onto the DE0-Nano over the built-in USB-Blaster.
rem Usage (inside board\quartus):   program.bat board_w32_n3_en31
rem quartus_pgm must be on PATH, or run this from the Quartus bin64 folder's prompt.
if "%~1"=="" (
  echo Usage: program.bat ^<project name^>   e.g.  program.bat board_w32_n3_en31
  exit /b 1
)
quartus_pgm -c "USB-Blaster" -m JTAG -o "p;%~1\output_files\%~1.sof"
