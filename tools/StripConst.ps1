$ErrorActionPreference = 'Continue'
$env:PATH = "D:\environment\flutter\bin;$env:PATH"
$root = 'D:\Personal\Desktop\Projects\OurVioletMemories.-main'
Set-Location $root

$esc = [char]27

function Get-ConstErrors {
  $raw = (dart analyze --format=machine 2>$null | Out-String)
  $clean = $raw -replace ($esc + '\[[0-9;]*m'), ''
  $list = @()
  foreach ($ln in ($clean -split "`r?`n")) {
    if ($ln -match '^ERROR\|COMPILE_TIME_ERROR\|CONST_WITH_NON_CONSTANT_ARGUMENT\|([^|]+)\|(\d+)\|(\d+)\|') {
      $list += [pscustomobject]@{ File = $matches[1]; Line = [int]$matches[2]; Col = [int]$matches[3] }
    }
  }
  return $list
}

function Remove-EnclosingConst {
  param([string]$text, [int]$off)
  # 收集从 off 向内/向外包裹的每层 '(' 位置（最多 14 层）
  $opens = New-Object System.Collections.Generic.List[int]
  $depth = 0
  $i = $off - 1
  while ($i -ge 0 -and $opens.Count -lt 14) {
    $c = $text[$i]
    if ($c -eq ')') { $depth++ }
    elseif ($c -eq '(') {
      if ($depth -eq 0) { $opens.Add($i) } else { $depth-- }
    }
    $i--
  }
  foreach ($open in $opens) {
    $j = $open - 1
    while ($j -ge 0 -and [char]::IsWhiteSpace($text[$j])) { $j-- }
    $identEnd = $j
    while ($j -ge 0 -and ($text[$j] -match '[A-Za-z0-9_$.]')) { $j-- }
    $identStart = $j + 1
    $k = $j
    while ($k -ge 0 -and [char]::IsWhiteSpace($text[$k])) { $k-- }
    if ($k -ge 4 -and $text.Substring($k - 4, 5) -eq 'const') {
      $before = ' '
      if (($k - 5) -ge 0) { $before = $text[($k - 5)] }
      if ($before -notmatch '[A-Za-z0-9_$]') {
        $start = if ($identStart -gt ($k - 4)) { $k - 4 } else { $identStart }
        return @{ Text = $text.Remove($k - 4, $identStart - ($k - 4)); Hit = $true }
      }
    }
    # 形如 const <Widget>[ ... ] 或 const [ ... ]
    if ($identStart -eq $identEnd + 1) {
      $m = $k - 4
      if ($m -ge 0 -and $text.Substring($k - 4, 5) -eq 'const') {
        $seg = $text.Substring($k + 1, $open - ($k + 1))
        if ($seg -match '^[\s<>,A-Za-z0-9_$.]*$') {
          return @{ Text = $text.Remove($k - 4, $open - ($k - 4)); Hit = $true }
        }
      }
    }
  }
  return @{ Text = $text; Hit = $false }
}

for ($round = 1; $round -le 10; $round++) {
  $errs = Get-ConstErrors
  if ($errs.Count -eq 0) { Write-Output "ROUND $round clean"; break }
  Write-Output "ROUND $round errors=$($errs.Count)"

  foreach ($g in ($errs | Group-Object File)) {
    $path = $g.Name
    if (-not (Test-Path $path)) { continue }
    $text = [System.IO.File]::ReadAllText($path)

    $starts = New-Object System.Collections.Generic.List[int]
    $starts.Add(0)
    for ($i = 0; $i -lt $text.Length; $i++) {
      if ($text[$i] -eq "`n") { $starts.Add($i + 1) }
    }

    $offs = @()
    foreach ($e in $g.Group) {
      $base = 0
      if (($e.Line - 1) -lt $starts.Count) { $base = $starts[$e.Line - 1] }
      $o = $base + $e.Col - 1
      if ($o -ge $text.Length) { $o = $text.Length - 1 }
      if ($o -ge 0) { $offs += $o }
    }
    $offs = $offs | Sort-Object -Descending -Unique

    $removed = 0
    foreach ($off in $offs) {
      $res = Remove-EnclosingConst -text $text -off $off
      if ($res.Hit) {
        $text = $res.Text
        $removed++
      } else {
        Write-Output ("  MISS {0}:{1}" -f (Split-Path $path -Leaf), $off)
      }
    }

    [System.IO.File]::WriteAllText($path, $text)
    Write-Output ("  {0}: removed {1}" -f (Split-Path $path -Leaf), $removed)
  }
}
