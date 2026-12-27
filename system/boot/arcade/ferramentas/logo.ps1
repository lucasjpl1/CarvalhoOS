# Gera ../logo.h com a transparencia do logo oficial, em 128x128. Rodar no Windows.
Add-Type -AssemblyName System.Drawing
$n = 128
$arcade = Split-Path $PSScriptRoot
$logo = [Drawing.Bitmap]::FromFile((Resolve-Path "$arcade\..\..\..\assets\brand\logo-carvalho.png"))
$b = New-Object Drawing.Bitmap $n, $n
$g = [Drawing.Graphics]::FromImage($b)
$g.InterpolationMode = 'HighQualityBicubic'
$g.DrawImage($logo, 0, 0, $n, $n)
$t = New-Object Text.StringBuilder
[void]$t.Append("// gerado por ferramentas/logo.ps1: transparencia do logo oficial, ${n}x${n}`nstatic const int LN=$n;`nstatic const unsigned char LOGO[]={`n")
for ($y = 0; $y -lt $n; $y++) {
    $l = for ($x = 0; $x -lt $n; $x++) { $b.GetPixel($x, $y).A }
    [void]$t.Append(($l -join ',') + ",`n")
}
[void]$t.Append("};`n")
[IO.File]::WriteAllText("$arcade\logo.h", $t.ToString())
