# collect_results.ps1 : build synth/results/results.csv from the per-run files.
#
# Usage (from the repo root, after run_all.ps1):
#   powershell -ExecutionPolicy Bypass -File synth/scripts/collect_results.ps1
#
# Reads synth/results/<run_id>/{flow.log, fit.summary | map.summary, fmax.txt,
# critical_path.rpt}. For a run that did not fit it also reads the fitter's
# error messages from flow.log.

$ErrorActionPreference = 'Stop'
$Results = (Resolve-Path (Join-Path $PSScriptRoot '..\results')).Path

$Runs = @(
    @{ n = 1;  id = 'run01_restoring_W32';  ip = 'restoring_divider';   role = 'cost';        top = 'div_top';  src = 'HEAD'; p = 'WIDTH'; v = 32 }
    @{ n = 2;  id = 'run02_restoring_W128'; ip = 'restoring_divider';   role = 'cost';        top = 'div_top';  src = 'HEAD'; p = 'WIDTH'; v = 128 }
    @{ n = 3;  id = 'run03_srt_W32';        ip = 'srt_divider';         role = 'performance'; top = 'srt_top';  src = 'HEAD'; p = 'WIDTH'; v = 32 }
    @{ n = 4;  id = 'run04_srt_W128';       ip = 'srt_divider';         role = 'performance'; top = 'srt_top';  src = 'HEAD'; p = 'WIDTH'; v = 128 }
    @{ n = 5;  id = 'run05_srt_v1_W32';     ip = 'srt_divider';         role = 'performance'; top = 'srt_top';  src = 'v1';   p = 'WIDTH'; v = 32 }
    @{ n = 6;  id = 'run06_srt_v1_W128';    ip = 'srt_divider';         role = 'performance'; top = 'srt_top';  src = 'v1';   p = 'WIDTH'; v = 128 }
    @{ n = 7;  id = 'run07_shiftadd_W32';   ip = 'shiftadd_multiplier'; role = 'cost';        top = 'mul_top';  src = 'HEAD'; p = 'WIDTH'; v = 32 }
    @{ n = 8;  id = 'run08_shiftadd_W128';  ip = 'shiftadd_multiplier'; role = 'cost';        top = 'mul_top';  src = 'HEAD'; p = 'WIDTH'; v = 128 }
    @{ n = 9;  id = 'run09_booth_W32';      ip = 'booth_multiplier';    role = 'performance'; top = 'booth_mul_unsigned_reg'; src = 'HEAD'; p = 'WIDTH'; v = 32 }
    @{ n = 10; id = 'run10_booth_W64';      ip = 'booth_multiplier';    role = 'performance'; top = 'booth_mul_unsigned_reg'; src = 'HEAD'; p = 'WIDTH'; v = 64 }
    @{ n = 11; id = 'run11_booth_W128';     ip = 'booth_multiplier';    role = 'performance'; top = 'booth_mul_unsigned_reg'; src = 'HEAD'; p = 'WIDTH'; v = 128; synthOnly = $true }
    @{ n = 12; id = 'run12_matmul_N3';      ip = 'matrix_multiplier';   role = 'performance'; top = 'systolic_matmul'; src = 'HEAD'; p = 'N'; v = 3 }
    @{ n = 13; id = 'run13_matmul_N5';      ip = 'matrix_multiplier';   role = 'performance'; top = 'systolic_matmul'; src = 'HEAD'; p = 'N'; v = 5 }
    @{ n = 14; id = 'run14_matmul_N7';      ip = 'matrix_multiplier';   role = 'performance'; top = 'systolic_matmul'; src = 'HEAD'; p = 'N'; v = 7 }
    @{ n = 15; id = 'run15_shiftadd_W64';   ip = 'shiftadd_multiplier'; role = 'cost';        top = 'mul_top';  src = 'HEAD'; p = 'WIDTH'; v = 64 }
)

# Latency in cycles from start to done (from the testbenches).
function Get-Latency($r) {
    $w = $r.v
    switch ($r.ip) {
        'restoring_divider'   { return @(($w + 1), ($w + 1)) }
        'shiftadd_multiplier' { return @(($w + 1), ($w + 1)) }
        'srt_divider'         { if ($r.src -eq 'v1') { return @(4, ($w + 3)) } else { return @(5, ($w + 4)) } }
        'booth_multiplier'    { return @(1, 1) }
        'matrix_multiplier'   { return @((3 * $w - 2), (3 * $w - 2)) }
    }
}

# "Key : 1,234 / 22,320 ( 5 % )" -> 1234
function Get-SummaryNumber([string[]]$lines, [string]$key) {
    foreach ($l in $lines) {
        if ($l -match ('^\s*' + [regex]::Escape($key) + '\s*:\s*([\d,]+)')) { return [int]($Matches[1] -replace ',', '') }
    }
    return $null
}

function Format-Num($x, [int]$d) { if ($null -eq $x) { '' } else { [Math]::Round([double]$x, $d).ToString([Globalization.CultureInfo]::InvariantCulture) } }

$rows = foreach ($r in $Runs) {
    $dir = Join-Path $Results $r.id
    $flowLog = Join-Path $dir 'flow.log'
    $log = if (Test-Path -LiteralPath $flowLog) { Get-Content -LiteralPath $flowLog } else { @() }
    $fitSum = Join-Path $dir 'fit.summary'
    $mapSum = Join-Path $dir 'map.summary'
    $sumFile = if (Test-Path -LiteralPath $fitSum) { $fitSum } elseif (Test-Path -LiteralPath $mapSum) { $mapSum } else { $null }
    $sum = if ($sumFile) { Get-Content -LiteralPath $sumFile } else { @() }

    $flowOk = [bool]($log | Select-String -SimpleMatch "FLOW_RESULT: $($r.id) rc=0")
    if ($r.synthOnly) {
        $flow = 'analysis_synthesis'
        $status = if ($flowOk) { 'SYNTHESIS ONLY' } else { 'FAILED' }
    }
    else {
        $flow = 'full_compile'
        if ($flowOk -and (Test-Path -LiteralPath $fitSum)) { $status = 'OK' }
        elseif ($log | Select-String -Pattern 'Error \(17\d{4}\)|Can''t fit|cannot fit|does not fit|requires more') { $status = 'DOES NOT FIT' }
        else { $status = 'FAILED' }
    }

    $ver = ''
    $vl = $sum | Where-Object { $_ -match '^Quartus Prime Version\s*:\s*(.+)$' } | Select-Object -First 1
    if ($vl -and $vl -match ':\s*(.+)$') { $ver = $Matches[1].Trim() }

    $les  = Get-SummaryNumber $sum 'Total logic elements'
    $comb = Get-SummaryNumber $sum 'Total combinational functions'
    $regs = Get-SummaryNumber $sum 'Total registers'
    if ($null -eq $regs) { $regs = Get-SummaryNumber $sum 'Dedicated logic registers' }
    $mult = Get-SummaryNumber $sum 'Embedded Multiplier 9-bit elements'
    $vpin = Get-SummaryNumber $sum 'Total virtual pins'

    $fmax = $null; $rfmax = $null
    $fmaxFile = Join-Path $dir 'fmax.txt'
    if (Test-Path -LiteralPath $fmaxFile) {
        $fl = Get-Content -LiteralPath $fmaxFile | Where-Object { $_ -match '^;\s*([\d.]+) MHz\s*;\s*([\d.]+) MHz\s*;\s*clk\s*;' } | Select-Object -First 1
        if ($fl -and $fl -match '^;\s*([\d.]+) MHz\s*;\s*([\d.]+) MHz') { $fmax = [double]$Matches[1]; $rfmax = [double]$Matches[2] }
    }

    $cFrom = ''; $cTo = ''; $cDelay = $null
    $cpFile = Join-Path $dir 'critical_path.rpt'
    if (Test-Path -LiteralPath $cpFile) {
        $cp = Get-Content -LiteralPath $cpFile
        $i = [Array]::FindIndex([string[]]$cp, [Predicate[string]] { param($s) $s -match '^; Summary of Paths' })
        if ($i -ge 0) {
            $row = $cp[($i + 4)]
            $cells = $row.Trim().Trim(';').Split(';') | ForEach-Object { $_.Trim() }
            # Slack ; From ; To ; Launch ; Latch ; Relationship ; Skew ; Data Delay
            $cFrom = $cells[1]; $cTo = $cells[2]; $cDelay = [double]$cells[7]
        }
    }

    $lat = Get-Latency $r
    $tclk = if ($fmax) { 1000.0 / $fmax } else { $null }
    $timing = ($null -ne $tclk) -and -not $r.synthOnly

    [pscustomobject][ordered]@{
        run                  = $r.n
        run_id               = $r.id
        ip                   = $r.ip
        role                 = $r.role
        top                  = $r.top
        source               = $r.src
        param                = "$($r.p)=$($r.v)"
        flow                 = $flow
        status               = $status
        logic_elements       = $les
        comb_functions       = $comb
        registers            = $regs
        emb_mult_9bit        = $mult
        virtual_pins         = $vpin
        fmax_mhz             = if ($timing) { Format-Num $fmax 2 } else { '' }
        restricted_fmax_mhz  = if ($timing) { Format-Num $rfmax 2 } else { '' }
        tclk_ns              = if ($timing) { Format-Num $tclk 3 } else { '' }
        latency_best_cycles  = $lat[0]
        latency_worst_cycles = $lat[1]
        time_best_ns         = if ($timing) { Format-Num ($lat[0] * $tclk) 2 } else { '' }
        time_worst_ns        = if ($timing) { Format-Num ($lat[1] * $tclk) 2 } else { '' }
        crit_from            = if ($timing) { $cFrom } else { '' }
        crit_to              = if ($timing) { $cTo } else { '' }
        crit_data_delay_ns   = if ($timing) { Format-Num $cDelay 3 } else { '' }
        quartus_version      = $ver
    }
}

$csv = Join-Path $Results 'results.csv'
$rows | ConvertTo-Csv -NoTypeInformation | ForEach-Object { $_ -replace '"', '' } | Set-Content -LiteralPath $csv -Encoding ascii
$rows | Format-Table run, run_id, status, logic_elements, registers, emb_mult_9bit, virtual_pins, fmax_mhz, restricted_fmax_mhz -AutoSize
