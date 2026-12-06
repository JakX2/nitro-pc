#!/usr/bin/env python3
"""Experimental retail-only controller and startup hooks. Use a private discovery cache."""
import argparse
import hashlib
import json
from pathlib import Path
from wiikit.dol import Image, Symbol
from wiikit.recomp import __main__ as r

RETAIL_SHA = '5c5dc9726bf1ed9bf98e97f9aa767d0a7ee29df85afef530c45079250bc3f98f'
CACHE_SHA = 'f86ba69288ca212cd332f650ea44e7eca580457c028f2728c65eafaf53b7c45c'
NAMES = {
    0x80503318:'KPADRead', 0x80520dc8:'__VIRetraceHandler',
    0x805294d8:'WPADGetAccGravityUnit', 0x805295d4:'WPADDisconnect',
    0x80529694:'WPADProbe', 0x80529720:'WPADSetSamplingCallback',
    0x805297a8:'WPADSetConnectCallback', 0x80529830:'WPADSetExtensionCallback',
    0x8052988c:'WPADGetDataFormat', 0x805298d0:'WPADSetDataFormat',
    0x805299dc:'WPADGetInfoAsync', 0x80529bfc:'WPADControlMotor',
    0x80529cc8:'WPADEnableMotor', 0x80529cfc:'WPADIsMotorEnabled',
    0x80529f18:'WPADSaveConfig', 0x8052a05c:'WPADSetAutoSamplingBuf',
    0x8052a3d4:'WPADIsSpeakerEnabled', 0x8052a418:'WPADControlSpeaker',
    0x8052ba68:'WPADSetSpeakerVolume', 0x8052bbf0:'WPADCanSendStreamData',
    0x8052bc74:'WPADSendStreamData', 0x8052beb8:'WPADIsDpdEnabled',
    0x8052bf8c:'WPADControlDpd', 0x8052db34:'WPADSetCallbackByKPAD',
    0x80503c2c:'KPADInit', 0x80503c38:'KPADInitEx', 0x80528310:'WPADInit',
    0x80513a70:'RealMode', 0x8050e86c:'OSSaveContext',
    0x8050e8ec:'OSLoadContext', 0x80515fe8:'OSCreateThread',
}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('dol', type=Path)
    p.add_argument('cache', type=Path)
    p.add_argument('out', type=Path)
    a = p.parse_args()
    if hashlib.sha256(a.dol.read_bytes()).hexdigest() != RETAIL_SHA:
        p.error('unexpected retail executable')
    if hashlib.sha256(a.cache.read_bytes()).hexdigest() != CACHE_SHA:
        p.error('unexpected discovery cache')
    if a.out.exists():
        p.error('output directory must be new')
    img = Image(str(a.dol))
    units = json.loads(a.cache.read_text())['units']
    if not set(NAMES) <= {s for s,e in units}:
        p.error('hook entry missing')
    img.symbols = [Symbol(s,e-s,1,2,'.text',NAMES.get(s,f'fn_{s:08X}')) for s,e in units]
    img._sym_addrs = [s.addr for s in img.symbols]
    img.by_name = {s.name:s for s in img.symbols}
    r.generate(img,str(a.out),comments=False,hook_files=[str(Path(r.RUNTIME)/'hooks.txt')])

if __name__ == '__main__':
    main()
