"""Records the acted voice lines for Wildmap's scenes.

Usage (see README.md for setup):
  python make_voices.py jobs                 # list what would be recorded
  python make_voices.py record WORK [N]      # record takes into WORK/takes (resumable; N = takes per line)
  python make_voices.py check WORK           # score every take: words heard, same person, emotion
  python make_voices.py build WORK           # best take -> trimmed, real laugh/gasp added, room, loudness -> assets/voice/*.ogg

A line's file name is md5("<voice>|<line>")[:12].ogg, where <line> is the
line as written in scenes_data.gd with the player's gender words filled in
({Bro} -> Bro / Hey you) but {name} and other {vars} left as they are. The
game (scripts/voice.gd) works out the same name, so a line that has no file
simply falls back to the phone's own voice.
"""
import os, sys, json, re, hashlib, csv, glob, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'voice')
sys.path.insert(0, HERE)
import lines as L

CAST = {k: v for k, v in json.load(open(os.path.join(HERE, 'cast.json'))).items() if not k.startswith('_')}

GENDER = {  # must match scripts/words.gd (only the words used in spoken lines matter)
    '{he}': ('he', 'she'), '{him}': ('him', 'her'), '{his}': ('his', 'her'), '{He}': ('He', 'She'), '{His}': ('His', 'Her'),
    '{sibling}': ('brother', 'sister'), '{child}': ('son', 'daughter'), '{grandchild}': ('grandson', 'granddaughter'),
    '{title}': ('Mr', 'Ms'), '{guy}': ('guy', 'girl'), '{Bro}': ('Bro', 'Hey you'), '{Brothers}': ('Brothers', 'Best friends'),
}


def fill(t, female):
    for k, v in GENDER.items():
        t = t.replace(k, v[1 if female else 0])
    return t


def voices_for(tok):
    """Which recorded voices a scene's cast token can speak with (see voice_id() in scripts/voice.gd)."""
    return {'you': ['player_m', 'player_f'], 'partner': ['partner_f', 'partner_m'],
            'f1': ['fr1_f', 'fr1_m'], 'f2': ['fr2_f', 'fr2_m'], 'f3': ['fr3_f', 'fr3_m'],
            'x': ['man', 'woman'], 'xm': ['man'], 'xf': ['woman']}.get(tok, [tok])


def acting():
    A = {}
    for r in csv.reader((l for l in open(os.path.join(HERE, 'acting.tsv')) if not l.startswith('#')), delimiter='\t'):
        if len(r) < 3:
            continue
        r += [''] * (5 - len(r))
        A[r[1]] = dict(how=r[2], spoken=r[3], nv=r[4])
    return A


def key(voice, line):
    return hashlib.md5(f'{voice}|{line}'.encode()).hexdigest()[:12]


def jobs():
    A = acting(); J = {}; missing = []
    for scene, tok, text in L.scene_lines():
        if tok == 'narrator' or scene.startswith('call:'):
            continue
        a = A.get(text)
        if a is None:
            missing.append((tok, text)); continue
        for v in voices_for(tok):
            if v not in CAST:
                missing.append((v, 'NO VOICE IN cast.json')); continue
            for fem in (False, True):
                line = fill(text, fem)
                spoken = fill(a['spoken'] or text, fem)
                if '{' in spoken:  # a name or a thing only known in play: say the line without it
                    spoken = re.sub(r',?\s*\{\w+\}', '', spoken)
                k = key(v, line)
                J[k] = dict(key=k, voice=v, line=line, spoken=spoken, how=a['how'], nv=a['nv'],
                            instruct=f"{CAST[v]} {a['how']} Natural film acting, like a real person in a movie, not reading.")
    return list(J.values()), missing


def record(work, takes=1):
    import torch, soundfile as sf, warnings, time
    warnings.filterwarnings('ignore'); torch.set_num_threads(2)
    from qwen_tts import Qwen3TTSModel
    m = Qwen3TTSModel.from_pretrained(os.environ.get('QWEN_VD', 'm/Qwen3-TTS-12Hz-1.7B-VoiceDesign'), device_map='cpu', dtype=torch.bfloat16)
    os.makedirs(f'{work}/takes', exist_ok=True)
    J, _ = jobs(); only = os.environ.get('ONLY')
    if only:
        J = [j for j in J if j['key'] in only.split(',')]
    for n in range(takes):
        for j in J:
            f = f"{work}/takes/{j['key']}_{n}.wav"
            if os.path.exists(f):
                continue
            t = time.time(); torch.manual_seed(1000 * n + int(j['key'][:6], 16) % 997)
            words = len(j['spoken'].split())
            w, sr = m.generate_voice_design(text=j['spoken'], instruct=j['instruct'], language='English',
                                            max_new_tokens=int(60 + words * 14), temperature=0.9)
            sf.write(f, w[0], sr)
            print(j['key'], n, j['voice'], round(len(w[0]) / sr, 1), 's in', round(time.time() - t), '|', j['spoken'], flush=True)


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'jobs'
    if cmd == 'jobs':
        J, miss = jobs()
        for j in J:
            print(j['key'], j['voice'], '|', j['spoken'])
        print(len(J), 'lines to record;', len(miss), 'missing:', miss[:20], file=sys.stderr)
    elif cmd == 'record':
        record(sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 1)
    else:
        import voice_post
        getattr(voice_post, cmd)(sys.argv[2])
