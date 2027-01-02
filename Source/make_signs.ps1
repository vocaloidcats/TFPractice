# Draws the numbers and the boards of the practice range: Assets/T_Numbers.png and Assets/T_Boards.png.
# Run it from the TFMods folder. make_range.py says which cell is which.
Add-Type -AssemblyName System.Drawing
function New-Sheet($W,$H,$Back){ $b=New-Object Drawing.Bitmap $W,$H,([Drawing.Imaging.PixelFormat]::Format24bppRgb); $g=[Drawing.Graphics]::FromImage($b); $g.SmoothingMode='AntiAlias'; $g.TextRenderingHint='AntiAlias'; $g.Clear($Back); return $b,$g }
function New-Font2($Size,$Style='Bold'){ New-Object Drawing.Font 'Bahnschrift',$Size,([Drawing.FontStyle]::$Style),([Drawing.GraphicsUnit]::Pixel) }
$out=Join-Path (Get-Location) 'TFPractice\Assets'
# White on black: the material cuts the black away.
$free=[Drawing.StringFormatFlags]::NoClip -bor [Drawing.StringFormatFlags]::NoWrap
$b,$g=New-Sheet 2048 1024 ([Drawing.Color]::Black)
$mid=New-Object Drawing.StringFormat; $mid.Alignment='Center'; $mid.LineAlignment='Center'; $mid.FormatFlags=$free
$i=0; foreach($n in 5,10,15,20,25,30,40,50,60,75,100,125){ $x=512*($i%4); $y=256*[math]::Floor($i/4)
  $g.DrawString("$n",(New-Font2 250),[Drawing.Brushes]::White,(New-Object Drawing.RectangleF $x,($y+38),512,256),$mid); $i++ }
$b.Save("$out\T_Numbers.png"); $b.Dispose()
$b,$g=New-Sheet 2048 2048 ([Drawing.Color]::FromArgb(29,26,32))
$yellow=New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(247,187,43)); $dark=New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(29,26,32)); $white=New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(229,230,232)); $grey=New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(150,150,156))
$left=New-Object Drawing.StringFormat; $left.Alignment='Near'; $left.LineAlignment='Center'; $left.FormatFlags=$free
$rows=@(@('F3','RECOIL LANE','Hold fire on the red dot and keep it still. Walk to any distance.'),@('F2','MOVING BOTS','They strafe, dash and jump, and never shoot back.'),@('F8','1V1 ROOM','For two players. Once both are inside, the round starts.'),@('M','DISTANCES','The numbers are the metres to the red dot.'))
$y=0; foreach($r in $rows){
  $g.FillRectangle($yellow,0,$y,470,512); $size=290
  $g.DrawString($r[0],(New-Font2 $size),$dark,(New-Object Drawing.RectangleF 0,($y+44),470,512),$mid)
  $g.DrawString($r[1],(New-Font2 180),$white,(New-Object Drawing.RectangleF 520,($y+80),1528,230),$left)
  $g.DrawString($r[2],(New-Font2 48 'Regular'),$grey,(New-Object Drawing.RectangleF 530,($y+320),1500,120),$left); $y+=512 }
$b.Save("$out\T_Boards.png"); $b.Dispose()
# The sign above the loadout station, 2 x 0.5 m.
$b,$g=New-Sheet 1024 256 ([Drawing.Color]::FromArgb(29,26,32))
$g.FillRectangle($yellow,0,0,24,256)
$g.DrawString('LOADOUT',(New-Font2 150),$white,(New-Object Drawing.RectangleF 60,38,960,150),$left)
$g.DrawString('Weapons, sights, abilities and gadgets',(New-Font2 42 'Regular'),$grey,(New-Object Drawing.RectangleF 86,180,930,60),$left)
$b.Save("$out\T_Station.png"); $b.Dispose()
