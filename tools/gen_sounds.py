"""Generate suara click + cue (dipanggil oleh GitHub Actions). Butuh numpy + espeak-ng."""
import os, subprocess, wave
import numpy as np

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')
os.makedirs(OUT, exist_ok=True)
SR = 44100

def save(name, data):
    d = (np.clip(data, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes())

def click(f, amp):
    t = np.arange(int(SR * 0.035)) / SR
    return amp * np.sin(2 * np.pi * f * t) * np.exp(-t * 90)

save('click_accent.wav', click(1800, 0.9))
save('click.wav', click(1100, 0.75))

for word in ['intro', 'verse', 'pre chorus', 'chorus', 'bridge', 'instrumental',
             'interlude', 'outro', 'tag', 'ending', 'one', 'two', 'three', 'four']:
    fn = 'cue_' + word.replace(' ', '_') + '.wav'
    subprocess.run(['espeak-ng', '-v', 'en-us', '-s', '190', '-a', '200',
                    '-w', os.path.join(OUT, fn), word], check=True)
print('OK:', sorted(os.listdir(OUT)))
