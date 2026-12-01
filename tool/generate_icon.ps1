Add-Type -AssemblyName System.Drawing
$bitmap = [System.Drawing.Bitmap]::new(1024, 1024)
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$background = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(11, 15, 23))
$orange = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255, 90, 54))
$dark = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(18, 24, 38))
$white = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(231, 236, 245))
$graphics.FillRectangle($background, 0, 0, 1024, 1024)
$path = [System.Drawing.Drawing2D.GraphicsPath]::new()
$path.AddArc(130, 224, 160, 160, 180, 90)
$path.AddArc(734, 224, 160, 160, 270, 90)
$path.AddArc(734, 640, 160, 160, 0, 90)
$path.AddArc(130, 640, 160, 160, 90, 90)
$path.CloseFigure()
$graphics.FillPath($orange, $path)
$graphics.FillRectangle($dark, 190, 284, 644, 456)
$points = @(
  [System.Drawing.Point]::new(432, 382),
  [System.Drawing.Point]::new(432, 642),
  [System.Drawing.Point]::new(646, 512)
)
$graphics.FillPolygon($white, $points)
$graphics.FillRectangle($orange, 362, 824, 300, 35)
$assetDir = Join-Path $PSScriptRoot '..\assets'
New-Item -ItemType Directory -Path $assetDir -Force | Out-Null
$target = Join-Path $assetDir 'icono.png'
$bitmap.Save($target, [System.Drawing.Imaging.ImageFormat]::Png)
$path.Dispose()
$background.Dispose()
$orange.Dispose()
$dark.Dispose()
$white.Dispose()
$graphics.Dispose()
$bitmap.Dispose()
