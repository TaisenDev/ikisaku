from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
root=Path(__file__).resolve().parent/'Resources'
root.mkdir(exist_ok=True)
for size,name in ((76,'Icon-76.png'),(152,'Icon-76@2x.png')):
    im=Image.new('RGB',(size,size),(24,31,38));d=ImageDraw.Draw(im);s=size/76
    d.rounded_rectangle((8*s,8*s,68*s,68*s),radius=13*s,outline=(0,206,230),width=round(2*s))
    d.polygon([(19*s,23*s),(35*s,27*s),(35*s,57*s),(19*s,53*s)],fill=(0,206,230))
    d.polygon([(41*s,27*s),(57*s,23*s),(57*s,53*s),(41*s,57*s)],fill=(195,246,250))
    im.save(root/name)
for size,name in (((768,1024),'Default-Portrait~ipad.png'),((1024,768),'Default-Landscape~ipad.png')):
    im=Image.new('RGB',size,(19,22,24));d=ImageDraw.Draw(im)
    font=None
    for path in ('/mnt/c/Windows/Fonts/segoeuil.ttf','C:/Windows/Fonts/segoeuil.ttf','/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'):
        try:font=ImageFont.truetype(path,38);break
        except OSError:pass
    d.text((size[0]/2,size[1]/2-10),'Ikisaku',fill=(0,206,230),font=font,anchor='mm')
    im.save(root/name)
