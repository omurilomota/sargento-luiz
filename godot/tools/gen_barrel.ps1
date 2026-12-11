# Gera o sprite do barril explosivo (asset gerado uma vez, commitado).
# Rodar (na raiz do repo):
#   powershell -ExecutionPolicy Bypass -File godot\tools\gen_barrel.ps1
# Saida: godot/assets/sprites/props/barril_00.png (64x64)
#
# O pack Kenney nao tem barril: os tiles 505-510 sao moveis (sofa, mesa,
# armario) — o tile_505 era usado como "barril" e lia como poltrona.
# Base: o circulo do tile_506 (mesa redonda) recolorido pixel a pixel
# para aco oxidado, com o vinco da tampa escurecido e a boca do barril.

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$Raiz = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Base = Join-Path $Raiz 'public\assets\sprites\topdown-shooter\PNG\Tiles\tile_506.png'
$Saida = Join-Path $Raiz 'godot\assets\sprites\props\barril_00.png'

$src = [System.Drawing.Image]::FromFile($Base)
$bmp = New-Object System.Drawing.Bitmap($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$src.Dispose()

# Rampa de oxido: par (luminancia 0..1, cor) do escuro da borda ao brilho.
$rampa = @(
    @(0.00, @( 52,  36,  26)),
    @(0.35, @(110,  64,  38)),
    @(0.65, @(150,  94,  52)),
    @(0.85, @(178, 128,  78)),
    @(1.00, @(205, 168, 116))
)
function CorOxido([double]$lum) {
    for ($i = 1; $i -lt $rampa.Count; $i++) {
        if ($lum -le $rampa[$i][0]) {
            $a = $rampa[$i - 1]; $b = $rampa[$i]
            $t = ([double]$lum - $a[0]) / ([double]$b[0] - $a[0])
            $cor = @()
            for ($k = 0; $k -lt 3; $k++) {
                $cor += [int]([double]$a[1][$k] + ([double]$b[1][$k] - [double]$a[1][$k]) * $t)
            }
            return $cor
        }
    }
    return [int[]]$rampa[$rampa.Count - 1][1]
}

$W = $bmp.Width; $H = $bmp.Height
$cx = ($W - 1) / 2.0; $cy = ($H - 1) / 2.0
$orig = [System.Drawing.Image]::FromFile($Base)
$srcBmp = New-Object System.Drawing.Bitmap($orig)
$orig.Dispose()

for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
        $p = $srcBmp.GetPixel($x, $y)
        if ($p.A -lt 128) { continue }
        $lum = (0.2126 * $p.R + 0.7152 * $p.G + 0.0722 * $p.B) / 255.0
        $cor = CorOxido $lum
        $fator = 1.0
        # Borda: pixel vizinho transparente escurece (vinco externo).
        $vizinhoVazio = $false
        foreach ($d in @(@(1, 0), @(-1, 0), @(0, 1), @(0, -1))) {
            $nx = $x + $d[0]; $ny = $y + $d[1]
            if ($nx -lt 0 -or $ny -lt 0 -or $nx -ge $W -or $ny -ge $H) { $vizinhoVazio = $true }
            elseif ($srcBmp.GetPixel($nx, $ny).A -lt 128) { $vizinhoVazio = $true }
        }
        if ($vizinhoVazio) { $fator *= 0.70 }
        # Vinco da tampa (anel) e boca do barril, por distancia ao centro.
        $dx = $x - $cx; $dy = $y - $cy
        $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
        if ($r -ge 19.0 -and $r -le 21.5) { $fator *= 0.76 }
        $bx = $x - ($cx + 10); $by = $y - ($cy - 9)
        if ([Math]::Sqrt($bx * $bx + $by * $by) -le 3.5) { $fator *= 0.72 }
        $nova = [System.Drawing.Color]::FromArgb($p.A,
            [int]($cor[0] * $fator), [int]($cor[1] * $fator), [int]($cor[2] * $fator))
        $bmp.SetPixel($x, $y, $nova)
    }
}

$srcBmp.Dispose()
$bmp.Save($Saida, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output "BARRIL OK: $Saida"
