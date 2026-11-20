import os,plistlib
from pathlib import Path
root=Path(__file__).resolve().parent
data=plistlib.loads((root/'Info.plist.in').read_bytes())
data['IKDevelopmentBuild']=os.environ.get('IKISAKU_DEVELOPMENT_BUILD')=='1'
# Never include a server address, authentication token or repository in the app.
(root/'Resources/Info.plist').write_bytes(plistlib.dumps(data,sort_keys=False))
