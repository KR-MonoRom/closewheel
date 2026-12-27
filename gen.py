import plistlib, math
from PIL import Image, ImageDraw
D='com.monorom.closewheel'
names=['Ripple wave','Fly in','Card flip','Spin bounce','One wheel','Double wheel','Spiral in','Roulette','Vortex','Bottom dial','3D carousel','Pulse wheel','C. Tornado','D. Heart','E. Infinity','F. Galaxy','G. Star burst','H. Wave ring','I. DNA helix','J. 3D globe','K. Fountain','L. Spinning square','M. Twin orbits','N. Atom']
def item(cell,label,key,default,**kw):
    return dict(cell=cell,label=label,key=key,default=default,defaults=D,**kw)
group=lambda label,**kw:dict(cell='PSGroupCell',label=label,**kw)
root={'title':'CloseWheel','items':[
 group('CloseWheel'), item('PSSwitchCell','Enabled','enabled',True),
 item('PSLinkListCell','Effect','style',4,detail='PSListItemsController',validTitles=names,validValues=list(range(24))),
 item('PSLinkListCell','Landing order','order',0,detail='PSListItemsController',validTitles=['A. Top to bottom','B. Around the wheel'],validValues=[0,1]),
 item('PSLinkListCell','Fly in from','sides',0,detail='PSListItemsController',validTitles=['Left and right','Left, right, top, bottom'],validValues=[0,1]),
 group('Fly in time (seconds)'), item('PSSliderCell','Fly in','flyin',0.7,min=0.2,max=2.0,showValue=True),
 group('Effect time (seconds)'), item('PSSliderCell','Effect','duration',1.5,min=0.3,max=5.0,showValue=True),
 group('Gap between landings (seconds)'), item('PSSliderCell','Gap','gap',0.08,min=0.0,max=0.3,showValue=True),
 group('Spin speed'), item('PSSliderCell','Speed','turns',1.0,min=0.5,max=3.0,showValue=True),
 group('Start delay (seconds)'), item('PSSliderCell','Delay','delay',0.0,min=0.0,max=1.0,showValue=True),
 group('Options',footerText='Instant close also speeds up opening and the app switcher. Respring after changing it.'),
 item('PSSwitchCell','Instant close','instant',True),
 item('PSSwitchCell','Reverse direction','reverse',False), item('PSSwitchCell','Include dock icons','dock',True)]}
plistlib.dump(root,open('prefs/Resources/Root.plist','wb'))
plistlib.dump(dict(CFBundleExecutable='CloseWheelPrefs',CFBundleIdentifier=D+'.prefs',CFBundlePackageType='BNDL',CFBundleShortVersionString='1.1.0',CFBundleVersion='1.1',NSPrincipalClass='CWRootListController'),open('prefs/Resources/Info.plist','wb'))
plistlib.dump({'entry':dict(cell='PSLinkCell',label='CloseWheel',bundle='CloseWheelPrefs',detail='CWRootListController',isController=True,icon='icon.png')},open('layout/Library/PreferenceLoader/Preferences/CloseWheel.plist','wb'))
S=1024
im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
d.rounded_rectangle([0,0,S-1,S-1],radius=230,fill='#26215C')
cols=['#D85A30','#EF9F27','#639922','#1D9E75','#378ADD','#7F77DD','#D4537E','#E24B4A']
for i,c in enumerate(cols):
    a=i/8*2*math.pi-math.pi/2; x=S/2+330*math.cos(a); y=S/2+330*math.sin(a)
    d.rounded_rectangle([x-90,y-90,x+90,y+90],radius=48,fill=c)
d.ellipse([S/2-105,S/2-105,S/2+105,S/2+105],fill='white')
for n,s in [('icon',29),('icon@2x',58),('icon@3x',87)]:
    im.resize((s,s),Image.LANCZOS).save(f'prefs/Resources/{n}.png')
im.resize((180,180),Image.LANCZOS).save('CloseWheel-icon.png')
