# =============================================================================
# Name     : NDAMUKUNDA Gasana Elie
# Student  : 20251SEN096 | Group C
# Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
# Phase VI | Task 5: format the two trace files with TKPROF
# Run      : in a PowerShell terminal, AFTER 01_trace_two_transactions.sql:
#              & ".\trace\02_run_tkprof.ps1"      (from the project folder)
# Output   : trace\txn_a_row_by_row_tkprof.txt
#            trace\txn_b_bulk_tkprof.txt
# Options  : sys=no        hide Oracle's own internal SQL
#            sort=exeela   slowest statements (execute elapsed time) first
# =============================================================================
$traceDir = "C:\app\GASANA\product\26ai\diag\rdbms\free\free\trace"
$tkprof   = "C:\app\GASANA\product\26ai\dbhomeFree\bin\tkprof.exe"
$outDir   = Split-Path -Parent $MyInvocation.MyCommand.Path

foreach ($pair in @(@("TXN_A_ROW_BY_ROW", "txn_a_row_by_row_tkprof.txt"),
                    @("TXN_B_BULK",       "txn_b_bulk_tkprof.txt"))) {
    # newest trace file with this identifier
    $trc = Get-ChildItem $traceDir -Filter "*_$($pair[0]).trc" |
           Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $trc) { Write-Output "No trace file found for $($pair[0])"; continue }
    # TKPROF cannot handle spaces in a path ("auca lessons doc"), so it writes
    # into the trace folder first and the file is then copied here
    $tmp = Join-Path $traceDir $pair[1]
    $out = Join-Path $outDir $pair[1]
    & $tkprof $trc.FullName $tmp sys=no sort=exeela | Out-Null
    Copy-Item $tmp $out -Force
    Write-Output "$($trc.Name)  ->  $out"
}

# summary lines to compare (the OVERALL TOTALS of each file)
foreach ($f in @("txn_a_row_by_row_tkprof.txt", "txn_b_bulk_tkprof.txt")) {
    Write-Output ""
    Write-Output "===== $f"
    $lines = Get-Content (Join-Path $outDir $f)
    $i = ($lines | Select-String -Pattern "OVERALL TOTALS FOR ALL RECURSIVE STATEMENTS").LineNumber
    if ($i) { $lines[($i - 1)..($i + 8)] }
    $lines | Select-String -Pattern "user  SQL statements in session|internal SQL statements|SQL statements in trace file|unique SQL statements" |
        ForEach-Object { $_.Line }
}
