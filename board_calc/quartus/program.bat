@echo off
rem program.bat : loads the calculator onto the DE0-Nano over the built-in USB-Blaster.
rem Usage (inside board_calc\quartus, after build.tcl):   program.bat
rem quartus_pgm must be on PATH, or run this from the Quartus bin64 folder's prompt.
quartus_pgm -c "USB-Blaster" -m JTAG -o "p;calc\output_files\calc.sof"
