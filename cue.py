"""Build a two-note, gently damped discovery sound from sinusoids."""
from math import exp, sin, pi
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory
import sys
import wave


def build_cue(work):
    rate = 24000
    duration = 0.255
    def note(t, freq, decay):
        if t <= 0:
            return 0
        phase = 2*pi*freq*(t+0.00052*(1-exp(-t/0.012)))
        return (1-exp(-t/0.003))*exp(-t/decay)*(
            sin(phase)+0.19*sin(phase*2.003)+0.045*sin(phase*3.02))
    def sample(t):
        tone = 0.30*note(t,784,0.037)+0.25*note(t-0.068,1174.66,0.049)
        return round(32767*tone*min(1,(duration-t)/0.035))
    path = work/'signal.wav'
    with wave.open(str(path),'wb') as f:
        f.setparams((1,2,rate,0,'NONE','not compressed'))
        f.writeframes(b''.join(struct.pack('<h',sample(i/rate)) for i in range(round(rate*duration))))
    tool = Path(__file__).resolve().parent/'For Modder'/'audio_assets.py'
    with TemporaryDirectory(dir=work) as temp:
        out = Path(temp)/'signal.lua'
        subprocess.run([sys.executable,'-X','utf8',str(tool),str(path),'--out',str(out)],check=True)
        return out.read_text(encoding='utf-8-sig')
