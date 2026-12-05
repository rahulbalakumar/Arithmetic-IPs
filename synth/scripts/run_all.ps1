# run_all.ps1 : drive the synthesis comparison runs, one at a time.
#
# Usage (from the repo root):
#   powershell -ExecutionPolicy Bypass -File synth/scripts/run_all.ps1 -Runs 7
#   powershell -ExecutionPolicy Bypass -File synth/scripts/run_all.ps1 -Runs "1,2,3,4,5,6,8,9,10,11,12,13,14"
#
# For each run: writes synth/work/<run_id>/run_cfg.tcl, compiles with
# make_and_compile.tcl, runs crit_path.tcl with quartus_sta (full compiles
# only), and copies the summaries into synth/results/<run_id>/.

param(
    [string]$Runs = '7,1,2,3,4,5,6,8,9,10,11,12,13,14,15',   # comma-separated run numbers
    [string]$QuartusBin = 'C:\altera_lite\25.1std\quartus\bin64'
)

$ErrorActionPreference = 'Stop'
$RunList = $Runs -split '[,\s]+' | Where-Object { $_ } | ForEach-Object { [int]$_ }
$Repo    = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Synth   = Join-Path $Repo 'synth'
$Scripts = Join-Path $Synth 'scripts'
$Work    = Join-Path $Synth 'work'
$Results = Join-Path $Synth 'results'
$Sdc     = Join-Path $Synth 'clk.sdc'
$QSh     = Join-Path $QuartusBin 'quartus_sh.exe'
$QSta    = Join-Path $QuartusBin 'quartus_sta.exe'

function Join-Files([string]$dir, [string[]]$names) {
    $names | ForEach-Object { Join-Path $dir $_ }
}

$restoring = Join-Files (Join-Path $Repo 'Restoring Divider\rtl') @('div_pkg.sv', 'div_ctrl.sv', 'div_datapath.sv', 'div_top.sv')
$srtNames  = @('srt_pkg.sv', 'lzc.sv', 'srt_qsel.sv', 'srt_ctrl.sv', 'srt_datapath.sv', 'srt_top.sv')
$srtHead   = Join-Files (Join-Path $Repo 'SRT Divider\rtl') $srtNames
$srtV1     = Join-Files (Join-Path $Work 'src_v1\SRT Divider\rtl') $srtNames
$shiftAdd  = Join-Files (Join-Path $Repo 'Shift Add Multiplier\rtl') @('mul_pkg.sv', 'mul_ctrl.sv', 'mul_datapath.sv', 'mul_top.sv')
# Every .sv directly in Booth Multiplier/rtl/ (rtl/top/ and archive/ excluded), plus the wrapper.
$booth     = @(Get-ChildItem (Join-Path $Repo 'Booth Multiplier\rtl') -Filter *.sv -File | Sort-Object Name | ForEach-Object FullName) +
             @(Join-Path $Synth 'booth_mul_unsigned_reg.sv')
$matmul    = Join-Files (Join-Path $Repo 'Matrix Multiplier Maximum Performance\parametrized\rtl') @('pe.sv', 'array_top.sv', 'skew_top.sv', 'matmul_ctrl.sv', 'systolic_matmul.sv')

$divPins  = @('dividend', 'divisor', 'quotient', 'remainder')
$mulPins  = @('multiplicand', 'multiplier', 'product')
$boothPins = @('A', 'B', 'product')
$matPins  = @('row_in', 'col_in', 'acc')

$RunTable = @{
    1  = @{ id = 'run01_restoring_W32';  top = 'div_top';  p = 'WIDTH'; v = 32;  files = $restoring; pins = $divPins;   flow = 'compile' }
    2  = @{ id = 'run02_restoring_W128'; top = 'div_top';  p = 'WIDTH'; v = 128; files = $restoring; pins = $divPins;   flow = 'compile' }
    3  = @{ id = 'run03_srt_W32';        top = 'srt_top';  p = 'WIDTH'; v = 32;  files = $srtHead;   pins = $divPins;   flow = 'compile' }
    4  = @{ id = 'run04_srt_W128';       top = 'srt_top';  p = 'WIDTH'; v = 128; files = $srtHead;   pins = $divPins;   flow = 'compile' }
    5  = @{ id = 'run05_srt_v1_W32';     top = 'srt_top';  p = 'WIDTH'; v = 32;  files = $srtV1;     pins = $divPins;   flow = 'compile' }
    6  = @{ id = 'run06_srt_v1_W128';    top = 'srt_top';  p = 'WIDTH'; v = 128; files = $srtV1;     pins = $divPins;   flow = 'compile' }
    7  = @{ id = 'run07_shiftadd_W32';   top = 'mul_top';  p = 'WIDTH'; v = 32;  files = $shiftAdd;  pins = $mulPins;   flow = 'compile' }
    8  = @{ id = 'run08_shiftadd_W128';  top = 'mul_top';  p = 'WIDTH'; v = 128; files = $shiftAdd;  pins = $mulPins;   flow = 'compile' }
    9  = @{ id = 'run09_booth_W32';      top = 'booth_mul_unsigned_reg'; p = 'WIDTH'; v = 32;  files = $booth; pins = $boothPins; flow = 'compile' }
    10 = @{ id = 'run10_booth_W64';      top = 'booth_mul_unsigned_reg'; p = 'WIDTH'; v = 64;  files = $booth; pins = $boothPins; flow = 'compile' }
    11 = @{ id = 'run11_booth_W128';     top = 'booth_mul_unsigned_reg'; p = 'WIDTH'; v = 128; files = $booth; pins = $boothPins; flow = 'map' }
    12 = @{ id = 'run12_matmul_N3';      top = 'systolic_matmul'; p = 'N'; v = 3; files = $matmul; pins = $matPins; flow = 'compile' }
    13 = @{ id = 'run13_matmul_N5';      top = 'systolic_matmul'; p = 'N'; v = 5; files = $matmul; pins = $matPins; flow = 'compile' }
    14 = @{ id = 'run14_matmul_N7';      top = 'systolic_matmul'; p = 'N'; v = 7; files = $matmul; pins = $matPins; flow = 'compile' }
    15 = @{ id = 'run15_shiftadd_W64';   top = 'mul_top';  p = 'WIDTH'; v = 64;  files = $shiftAdd;  pins = $mulPins;   flow = 'compile' }
}

function ConvertTo-TclPath([string]$p) { '{' + ($p -replace '\\', '/') + '}' }

# Cut one panel out of a Quartus .rpt: from the border line above its title
# to the first blank line after it.
function Get-RptSection([string]$rpt, [string]$title) {
    if (-not (Test-Path -LiteralPath $rpt)) { return $null }
    $lines = Get-Content -LiteralPath $rpt
    $pattern = '^; ' + [regex]::Escape($title) + '\s*;'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match $pattern) {
            $start = [Math]::Max(0, $i - 1)
            $end = $i
            while ($end + 1 -lt $lines.Count -and $lines[$end + 1].Trim() -ne '') { $end++ }
            return ($lines[$start..$end] -join "`r`n")
        }
    }
    return $null
}

foreach ($n in $RunList) {
    $r = $RunTable[$n]
    $id = $r.id
    $proj = Join-Path $Work $id
    $res  = Join-Path $Results $id
    New-Item -ItemType Directory -Force $proj, $res | Out-Null

    foreach ($f in $r.files) { if (-not (Test-Path -LiteralPath $f)) { throw "Missing RTL file for ${id}: $f" } }

    $cfg = @(
        "set run_id $id"
        "set top $($r.top)"
        "set param_name $($r.p)"
        "set param_value $($r.v)"
        "set flow $($r.flow)"
        "set sdc $(ConvertTo-TclPath $Sdc)"
        "set files [list $((($r.files | ForEach-Object { ConvertTo-TclPath $_ }) -join ' '))]"
        "set vpins [list $($r.pins -join ' ')]"
    )
    $cfgPath = Join-Path $proj 'run_cfg.tcl'
    Set-Content -LiteralPath $cfgPath -Value $cfg -Encoding ascii

    $flowLog = Join-Path $res 'flow.log'
    $t0 = Get-Date
    Write-Host "[$($t0.ToString('HH:mm:ss'))] $id : $($r.flow) ..."
    Push-Location -LiteralPath $proj
    try {
        cmd /c "`"$QSh`" -t `"$(Join-Path $Scripts 'make_and_compile.tcl')`" run_cfg.tcl > `"$flowLog`" 2>&1"
        $rc = $LASTEXITCODE
        $out = Join-Path $proj 'output_files'

        $fitOk = ($r.flow -eq 'compile') -and ($rc -eq 0) -and (Test-Path -LiteralPath (Join-Path $out "$id.sta.rpt"))
        if ($fitOk) {
            Copy-Item -LiteralPath (Join-Path $out "$id.fit.summary") (Join-Path $res 'fit.summary') -Force
            $staLog = Join-Path $proj 'crit_path.log'
            cmd /c "`"$QSta`" -t `"$(Join-Path $Scripts 'crit_path.tcl')`" $id `"$(Join-Path $res 'critical_path.rpt')`" > `"$staLog`" 2>&1"
            if ($LASTEXITCODE -ne 0) { Write-Host "  WARNING: crit_path.tcl failed, see $staLog" }
            $fmax = Get-RptSection (Join-Path $out "$id.sta.rpt") 'Slow 1200mV 85C Model Fmax Summary'
            if ($fmax) { Set-Content -LiteralPath (Join-Path $res 'fmax.txt') -Value $fmax -Encoding ascii }
            else { Write-Host '  WARNING: Fmax section not found' }
            $ent = Get-RptSection (Join-Path $out "$id.fit.rpt") 'Fitter Resource Utilization by Entity'
            if ($ent) { Set-Content -LiteralPath (Join-Path $res 'resources_by_entity.txt') -Value $ent -Encoding ascii }
        }
        else {
            # Analysis & Synthesis only, or the fitter failed: keep the A&S numbers.
            $ms = Join-Path $out "$id.map.summary"
            if (Test-Path -LiteralPath $ms) { Copy-Item -LiteralPath $ms (Join-Path $res 'map.summary') -Force }
            $ent = Get-RptSection (Join-Path $out "$id.map.rpt") 'Analysis & Synthesis Resource Utilization by Entity'
            if ($ent) { Set-Content -LiteralPath (Join-Path $res 'resources_by_entity.txt') -Value $ent -Encoding ascii }
        }
    }
    finally { Pop-Location }
    $dt = (Get-Date) - $t0
    Write-Host ("[{0}] {1} : rc={2}, {3:N1} min" -f (Get-Date).ToString('HH:mm:ss'), $id, $rc, $dt.TotalMinutes)
}
