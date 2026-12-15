$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$project=Split-Path -Parent $PSScriptRoot
$root=Join-Path $project 'platform-config\icons'
$source=[Drawing.Bitmap]::FromFile((Join-Path $project 'design\BiliZ-master.png'))
function Export-BiliZLauncher([int]$size,[int]$content,[string]$path){
    $bitmap=[Drawing.Bitmap]::new($size,$size)
    $graphics=[Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.Clear([Drawing.Color]::FromArgb(248,127,181))
        $inset=($size-$content)/2
        $graphics.DrawImage($source,$inset,$inset,$content,$content)
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) | Out-Null
        $bitmap.Save($path,[Drawing.Imaging.ImageFormat]::Png)
    } finally { $graphics.Dispose(); $bitmap.Dispose() }
}
try {
    foreach($pair in @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}.GetEnumerator()){
        Export-BiliZLauncher $pair.Value $pair.Value (Join-Path $root "mipmap-$($pair.Key)\ic_launcher.png")
    }
    Export-BiliZLauncher 432 288 (Join-Path $root 'drawable-nodpi\biliz_foreground.png')
} finally { $source.Dispose() }
