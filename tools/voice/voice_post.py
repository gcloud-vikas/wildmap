"""Checks the recorded takes and turns the best one of each line into the game's .ogg.

check WORK: listens to every take in WORK/takes with speech recognition (are all
  the words there, nothing extra?) and a voice print (does this character sound
  like the same person as in their other lines?). Writes WORK/check.json and
  prints the takes that should be recorded again.
build WORK: the best take of each line -> silence trimmed, a real human laugh /
  gasp / sigh added where acting.tsv asks for one (never read out by the voice
  tool: that is what made laughs sound like "hehehe"), a light shared room,
  even loudness -> assets/voice/<key>.ogg (mono, 22 kHz, Ogg Vorbis).

Needs: sherpa-onnx (Whisper base.en from the k2-fsa GitHub releases in
WORK/asr), resemblyzer, pyloudnorm, librosa, soundfile, scipy, ffmpeg.
Real sounds: CC0 clips from FSD50K in WORK/nv (see real_sounds.tsv).
"""
import os, sys, json, re, glob, subprocess
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_voices as MV

FEMALE = {'player_f', 'partner_f', 'sam', 'asha', 'kara', 'lin', 'maya', 'priya', 'tara', 'meera', 'anya', 'meena',
          'doc', 'nurse', 'woman', 'fr1_f', 'fr2_f', 'fr3_f'}
# Real people (CC0, FSD50K / Freesound ids): one per kind and voice type.
NV = {('gasp', 'f'): 'big_gasp_343878', ('gasp', 'm'): 'Male_Gasp_1_344407',
      ('laugh', 'f'): 'Girl_Chuckle_377742', ('laugh', 'm'): 'Laugh_male_quiet_166141',
      ('laugh', 'dex'): 'Laugh_cocky_male_166138',
      ('sigh', 'f'): 'Sigh_1_Female_318084', ('sigh', 'm'): 'Sigh_1_Male_318083'}
SR = 22050


def load(f, sr=16000):
    return np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', f, '-f', 'f32le', '-ar', str(sr), '-ac', '1', '-'],
                                        capture_output=True).stdout, np.float32).astype(np.float64)


def words(t):
    t = t.lower().replace("'", '').replace('-', ' ')
    N = 'zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty'.split()
    t = re.sub(r'\b(\d+)\b', lambda m: N[int(m[1])] if int(m[1]) <= 20 else {'30': 'thirty', '100': 'hundred'}.get(m[1], m[1]), t)
    t = t.replace('alright', 'all right').replace('gotcha', 'got you')
    same = {'hear': 'here', 'harbour': 'harbor', 'favourite': 'favorite', 'colour': 'color'}
    return [same.get(w, w) for w in re.sub(r'[^a-z ]', ' ', t).split() if w]


def wer(ref, hyp):
    r, h = words(ref), words(hyp)
    if ''.join(r) == ''.join(h):          # "to night" for "tonight"
        return 0.0
    h = [w for i, w in enumerate(h) if i == 0 or w != h[i - 1] or (i > 0 and w in r and r.count(w) > 1)]   # Whisper repeats words on short clips
    if not r:
        return 0.0
    d = list(range(len(h) + 1))
    for i in range(1, len(r) + 1):
        p, d[0] = d[0], i
        for j in range(1, len(h) + 1):
            p, d[j] = d[j], min(d[j] + 1, d[j - 1] + 1, p + (r[i - 1] != h[j - 1]))
    return d[len(h)] / len(r)


def check(work):
    import sherpa_onnx
    os.environ.setdefault("TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD", "1")  # resemblyzer ships its weights in the old format (from PyPI)
    from resemblyzer import VoiceEncoder, preprocess_wav
    a = f'{work}/asr/sherpa-onnx-whisper-base.en/base.en-'
    R = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=a + 'encoder.onnx', decoder=a + 'decoder.onnx',
                                                   tokens=a + 'tokens.txt', num_threads=1)
    E = VoiceEncoder('cpu')
    J, _ = MV.jobs()
    old = json.load(open(f'{work}/check.json')) if os.path.exists(f'{work}/check.json') else {}
    res = {}
    for j in J:
        for f in sorted(glob.glob(f"{work}/takes/{j['key']}_*.wav")):
            n = os.path.basename(f)
            if n in old and old[n].get('mtime') == os.path.getmtime(f):
                res[n] = old[n]; res[n]['wer'] = wer(j['spoken'], old[n]['heard']); continue
            x = load(f).astype(np.float32)
            s = R.create_stream(); s.accept_waveform(16000, np.concatenate([np.zeros(4000, np.float32), x, np.zeros(4000, np.float32)]))
            R.decode_stream(s); heard = s.result.text.strip()
            emb = E.embed_utterance(preprocess_wav(x, 16000)) if len(x) > 8000 else np.zeros(256)
            res[n] = dict(key=j['key'], voice=j['voice'], spoken=j['spoken'], heard=heard, wer=wer(j['spoken'], heard),
                          sec=len(x) / 16000, emb=[float(v) for v in emb], mtime=os.path.getmtime(f))
    # voice print: how close each take is to that character's usual voice
    by = {}
    for n, r in res.items():
        by.setdefault(r['voice'], []).append(n)
    for v, ns in by.items():
        M = np.array([res[n]['emb'] for n in ns]); c = np.median(M, 0); c /= np.linalg.norm(c) + 1e-9
        for n in ns:
            e = np.array(res[n]['emb']); res[n]['sim'] = float(e @ c / (np.linalg.norm(e) + 1e-9))
    json.dump(res, open(f'{work}/check.json', 'w'))
    bad = redo_list(res)
    for n in sorted(res, key=lambda n: (res[n]['voice'], n)):
        r = res[n]
        if r['key'] in bad:
            print(f"{n:18} {r['voice']:10} wer {r['wer']:.2f} sim {r['sim']:.2f} {r['sec']:4.1f}s | {r['spoken']} | heard: {r['heard']}")
    print(len(res), 'takes,', len(bad), 'lines need another take:', ','.join(sorted(bad)))


def too_long(r):   # a take much longer than its words need (the tool sometimes rambles or hums)
    return r['sec'] > 1.5 + len(words(r['spoken'])) * 0.75 + 0.8 * r['spoken'].count('...')


def min_sim(r):     # one-word shouts sound less like the speaker's usual voice
    return 0.55 if len(words(r['spoken'])) <= 2 else 0.68


def score(r):
    return r['sim'] - 2.0 * r['wer'] - (0.5 if too_long(r) else 0.0)


def redo_list(res):
    best = {}
    for n, r in res.items():
        if r['key'] not in best or score(r) > score(best[r['key']]):
            best[r['key']] = r
    def wrong(r):
        n = len(words(r['spoken'])); e = round(r['wer'] * n)
        return e > max(1, 0.2 * n) or (e == 1 and n <= 3)
    return {k for k, r in best.items() if wrong(r) or r['sim'] < min_sim(r) or too_long(r)}


def trim(x, sr, db=38):
    k = int(sr * 0.02)
    e = np.array([np.sqrt(np.mean(x[i:i + k] ** 2) + 1e-12) for i in range(0, max(1, len(x) - k), k // 2)])
    g = np.where(e > e.max() * 10 ** (-db / 20))[0]
    a = max(0, g[0] * k // 2 - int(0.03 * sr)); b = min(len(x), g[-1] * k // 2 + k + int(0.12 * sr))
    y = x[a:b].copy(); n = min(int(0.02 * sr), len(y) // 4); y[:n] *= np.linspace(0, 1, n)
    m = min(int(0.08 * sr), len(y) // 3); y[-m:] *= np.cos(np.linspace(0, np.pi / 2, m)); return y


def rms(x):
    return np.sqrt(np.mean(np.sort(np.abs(x))[-max(1, int(len(x) * .3)):] ** 2) + 1e-12)


def room(x, sr, size=0.18, wet=-23):
    from scipy.signal import butter, sosfilt, fftconvolve
    r = np.random.default_rng(1); t = np.arange(int(size * 2.5 * sr)) / sr
    ir = r.standard_normal(len(t)) * np.exp(-t * 6.9 / size); ir[:int(.005 * sr)] = 0
    ir = sosfilt(butter(2, [250, 5000], 'bp', fs=sr, output='sos'), ir); ir /= np.sqrt((ir ** 2).sum())
    y = np.concatenate([x, np.zeros(int(0.15 * sr))]); z = fftconvolve(x, ir)[:len(y)]; y[:len(z)] += z * 10 ** (wet / 20)
    return y


def build(work):
    import pyloudnorm
    from scipy.signal import butter, sosfilt
    res = json.load(open(f'{work}/check.json'))
    best = {}
    for n, r in res.items():
        if r['key'] not in best or score(r) > score(res[best[r['key']]]):
            best[r['key']] = n
    out = MV.OUT; os.makedirs(out, exist_ok=True)
    J, _ = MV.jobs(); meter = pyloudnorm.Meter(SR); rows = []
    keep = set()
    for j in J:
        if j['key'] not in best:
            continue
        x = trim(load(f"{work}/takes/{best[j['key']]}", SR), SR)
        x = sosfilt(butter(2, 70, 'hp', fs=SR, output='sos'), x)
        nv = j['nv'].strip()
        if nv:
            kind = nv.strip('<>'); g = 'f' if j['voice'] in FEMALE else 'm'
            s = NV.get((kind, j['voice'])) or NV[(kind, g)]
            y = trim(sosfilt(butter(2, 90, 'hp', fs=SR, output='sos'), load(f'{work}/nv/{s}.wav', SR)), SR, 28)[:int(1.2 * SR)]
            f = int(0.1 * SR); y[-f:] *= np.cos(np.linspace(0, np.pi / 2, f)) ** 2
            y *= rms(x) / rms(y) * 10 ** (-7 / 20)
            gap = np.zeros(int(0.06 * SR))
            x = np.concatenate([y, gap, x]) if nv.endswith('>') else np.concatenate([x, gap, y])
        x = room(x, SR)
        try:
            x = pyloudnorm.normalize.loudness(x, meter.integrated_loudness(x), -17.0)
        except Exception:
            x = x / (np.abs(x).max() + 1e-9) * 0.5
        pk = np.abs(x).max()
        if pk > 0.89:
            x *= 0.89 / pk
        f = f"{out}/{j['key']}.ogg"; keep.add(os.path.basename(f))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '1', f],
                       input=x.astype(np.float32).tobytes(), check=True)
        rows.append(f"{j['key']}\t{j['voice']}\t{len(x) / SR:.1f}\t{j['line']}")
    for f in glob.glob(f'{out}/*.ogg'):
        if os.path.basename(f) not in keep:
            os.remove(f); i = f + '.import'
            if os.path.exists(i):
                os.remove(i)
    open(os.path.join(HERE, 'recorded.tsv'), 'w').write('# key\tvoice\tseconds\tline (the game finds the file by md5("voice|line"))\n' + '\n'.join(sorted(rows, key=lambda r: r.split('\t')[1])) + '\n')
    tot = sum(os.path.getsize(f) for f in glob.glob(f'{out}/*.ogg'))
    print(len(rows), 'lines built,', round(tot / 1e6, 2), 'MB')
