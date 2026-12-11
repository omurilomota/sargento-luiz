# Gera os sprites dos 17 chefes e os frames de caminhada das familias.
# Rodar (na raiz do repo):
#   powershell -ExecutionPolicy Bypass -File godot\tools\gen_boss_sprites.ps1
# Saidas: godot/assets/sprites/bosses/<nome>.png (96x96) e
#         godot/assets/sprites/player/<fam>_walk<0-3>.png (64x64)
# So usa sprites do pack Kenney ja licenciado no repo + formas
# geometricas simples como acessorios (asset gerado uma vez, commitado).

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$Raiz = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Pack = Join-Path $Raiz 'public\assets\sprites\topdown-shooter\PNG'

function Cor([int]$r, [int]$g, [int]$b) {
    return New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, $r, $g, $b))
}
function Ret($g, $x, $y, $w, $h, $cor) { $g.FillRectangle($cor, $x, $y, $w, $h) }
function Circ($g, $cx, $cy, $r, $cor) { $g.FillEllipse($cor, $cx - $r, $cy - $r, $r * 2, $r * 2) }
function Poli($g, $pontos, $cor) {
    $arr = @()
    foreach ($p in $pontos) { $arr += New-Object System.Drawing.Point($p[0], $p[1]) }
    $g.FillPolygon($cor, [System.Drawing.Point[]]$arr)
}
function Sprite($g, $rel, $cx, $baseY, $altura) {
    $img = [System.Drawing.Image]::FromFile((Join-Path $Pack $rel))
    $larg = [int]($img.Width * $altura / $img.Height)
    $g.DrawImage($img, [int]($cx - $larg / 2), [int]($baseY - $altura), $larg, $altura)
    $img.Dispose()
}
function Ombreiras($g, $cor) {
    Ret $g 14 50 15 10 $cor
    Ret $g 67 50 15 10 $cor
}
function Coroa($g) {
    Poli $g @(@(34, 27), @(40, 11), @(47, 22), @(54, 8), @(60, 20), @(66, 13), @(64, 28), @(34, 28)) (Cor 200 162 74)
}
function Antena($g, $r, $g2, $b) {
    Ret $g 47 13 2 15 (Cor 120 124 128)
    Circ $g 48 11 3 (Cor $r $g2 $b)
}
function Chifres($g) {
    $cor = Cor 216 208 188
    Poli $g @(@(36, 30), @(28, 15), @(44, 27)) $cor
    Poli $g @(@(60, 30), @(68, 15), @(52, 27)) $cor
}

function AcessorioTras($g, $nome) {
    switch ($nome) {
        'vigia'         { Ombreiras $g (Cor 58 65 72) }
        'sentinel'      { Ombreiras $g (Cor 74 80 88) }
        'nucleo'        { Sprite $g 'Tiles\tile_505.png' 48 92 84 }
        'torre'         {
            foreach ($xy in @(@(18, 80), @(42, 80), @(66, 80), @(30, 58), @(54, 58))) {
                Sprite $g 'Tiles\tile_505.png' $xy[0] $xy[1] 24
            }
        }
        'mothership'    {
            $g.FillEllipse((Cor 91 107 120), 8, 60, 80, 26)
            Circ $g 24 72 3 (Cor 110 200 220)
            Circ $g 48 76 3 (Cor 230 200 90)
            Circ $g 72 72 3 (Cor 220 90 80)
        }
        'cirurgiao'     { Ret $g 25 46 46 40 (Cor 207 212 214) }
        'crystalQueen'  {
            Poli $g @(@(16, 54), @(24, 30), @(32, 54)) (Cor 127 182 201)
            Poli $g @(@(80, 54), @(72, 30), @(64, 54)) (Cor 127 182 201)
        }
        'infernoPrime'  {
            Poli $g @(@(18, 60), @(27, 30), @(35, 58)) (Cor 200 100 50)
            Poli $g @(@(78, 60), @(69, 30), @(61, 58)) (Cor 200 100 50)
            Poli $g @(@(24, 58), @(30, 40), @(36, 58)) (Cor 230 150 60)
            Poli $g @(@(72, 58), @(66, 40), @(60, 58)) (Cor 230 150 60)
        }
        'alphaWolf'     {
            $cor = Cor 122 98 68
            Poli $g @(@(37, 29), @(33, 14), @(45, 25)) $cor
            Poli $g @(@(59, 29), @(63, 14), @(51, 25)) $cor
        }
        'leviathan'     { Poli $g @(@(43, 27), @(48, 8), @(53, 27)) (Cor 74 112 134) }
        'gargula'       {
            $cor = Cor 60 64 72
            Poli $g @(@(30, 48), @(6, 30), @(10, 64), @(28, 60)) $cor
            Poli $g @(@(66, 48), @(90, 30), @(86, 64), @(68, 60)) $cor
        }
        'reiMutante'    {
            $cor = Cor 216 208 188
            Poli $g @(@(16, 52), @(22, 36), @(30, 52)) $cor
            Poli $g @(@(80, 52), @(74, 36), @(66, 52)) $cor
        }
    }
}

function AcessorioFrente($g, $nome) {
    switch ($nome) {
        'vigia'        { Antena $g 220 70 60 }
        'sentinel'     { Ret $g 35 34 26 6 (Cor 20 22 26); Antena $g 230 200 90 }
        'nucleo'       { Circ $g 48 60 5 (Cor 235 140 60) }
        'transformador' {
            Poli $g @(@(78, 18), @(67, 43), @(75, 43), @(63, 68), @(85, 39), @(74, 39)) (Cor 235 200 80)
        }
        'pedagiario'   {
            Ret $g 15 34 3 42 (Cor 106 90 68)
            Ret $g 7 17 26 16 (Cor 160 128 80)
            Ret $g 10 20 20 10 (Cor 90 74 52)
        }
        'maquinista'   {
            Ret $g 35 25 26 7 (Cor 46 42 38)
            Ret $g 32 31 32 3 (Cor 46 42 38)
        }
        'capitao'      {
            Ret $g 35 27 26 5 (Cor 61 82 49)
            Circ $g 48 59 3 (Cor 220 180 90)
        }
        'cirurgiao'    {
            $vermelho = Cor 160 58 48
            Ret $g 45 52 6 17 $vermelho
            Ret $g 40 58 16 6 $vermelho
        }
        'crystalQueen' { Coroa $g }
        'rogerioInf'   {
            $gosma = Cor 110 170 80
            Circ $g 30 88 4 $gosma
            Circ $g 48 91 5 $gosma
            Circ $g 66 88 4 $gosma
            Ret $g 40 30 17 5 (Cor 232 226 208)
        }
        'gargula'      { Chifres $g }
        'reiMutante'   { Coroa $g }
    }
}

$Chefies = @(
    @('vigia', 'Robot 1\robot1_gun.png', 64),
    @('sentinel', 'Robot 1\robot1_gun.png', 64),
    @('mothership', 'Robot 1\robot1_gun.png', 52),
    @('nucleo', 'Robot 1\robot1_gun.png', 56),
    @('transformador', 'Robot 1\robot1_gun.png', 64),
    @('torre', 'Robot 1\robot1_gun.png', 44),
    @('pedagiario', 'Man Brown\manBrown_gun.png', 64),
    @('maquinista', 'Man Brown\manBrown_gun.png', 64),
    @('capitao', 'Soldier 1\soldier1_gun.png', 64),
    @('cirurgiao', 'Man Blue\manBlue_gun.png', 64),
    @('crystalQueen', 'Woman Green\womanGreen_gun.png', 64),
    @('infernoPrime', 'Hitman 1\hitman1_gun.png', 64),
    @('rogerioInf', 'Survivor 1\survivor1_gun.png', 64),
    @('alphaWolf', 'Zombie 1\zoimbie1_gun.png', 72),
    @('leviathan', 'Zombie 1\zoimbie1_gun.png', 72),
    @('gargula', 'Zombie 1\zoimbie1_gun.png', 72),
    @('reiMutante', 'Zombie 1\zoimbie1_gun.png', 72)
)

$SaidaBosses = Join-Path $Raiz 'godot\assets\sprites\bosses'
New-Item -ItemType Directory -Force $SaidaBosses | Out-Null
foreach ($c in $Chefies) {
    $nome = $c[0]; $base = $c[1]; $altura = [int]$c[2]
    $bmp = New-Object System.Drawing.Bitmap 96, 96, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
    AcessorioTras $g $nome
    Sprite $g $base 48 92 $altura
    AcessorioFrente $g $nome
    $bmp.Save((Join-Path $SaidaBosses "$nome.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    Write-Output "boss $nome"
}

# Frames de caminhada: 4 poses derivadas da pose gun (giro/escala por frame).
$Familias = @(
    @('soldier1', 'Soldier 1\soldier1_gun.png'),
    @('survivor1', 'Survivor 1\survivor1_gun.png'),
    @('robot1', 'Robot 1\robot1_gun.png'),
    @('manBlue', 'Man Blue\manBlue_gun.png'),
    @('zombie1', 'Zombie 1\zoimbie1_gun.png')
)
$Frames = @(
    @(1.0, 0, 0), @(0.93, 2, -3), @(1.03, -2, 2), @(0.95, 1, 3)
)
$SaidaPlayer = Join-Path $Raiz 'godot\assets\sprites\player'
foreach ($fam in $Familias) {
    $img = [System.Drawing.Image]::FromFile((Join-Path $Pack $fam[1]))
    for ($f = 0; $f -lt 4; $f++) {
        $bmp = New-Object System.Drawing.Bitmap 64, 64, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
        $estado = $g.Save()
        $g.TranslateTransform(32, 58)
        $g.RotateTransform($Frames[$f][2])
        $g.ScaleTransform(1, $Frames[$f][0])
        $altura = 56
        $larg = [int]($img.Width * $altura / $img.Height)
        $g.DrawImage($img, -$larg / 2, -$altura + $Frames[$f][1], $larg, $altura)
        $g.Restore($estado)
        $bmp.Save((Join-Path $SaidaPlayer "$($fam[0])_walk$f.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $bmp.Dispose()
    }
    $img.Dispose()
    Write-Output "walk $($fam[0])"
}
Write-Output "GEN_BOSS_SPRITES_OK"
