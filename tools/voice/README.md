# Acted voices

The scene lines and the mission talk lines are acted recordings in `assets/voice/`.
Anything without a recording (people chatting around the island, generated lines)
still uses the phone's own voice. Narration stays as captions.

The same way of working as Barefoot King's voices (Dec 2026): a free voice tool
that takes acting directions, real human laughs and gasps instead of read ones,
and every take checked by listening software.

## Files

- `cast.json`: one voice per speaker, described in words (age, accent, character).
  Nobody real is copied. Speakers that can be a man or a woman have both:
  `player_m/_f` (you), `partner_m/_f` (whoever you date), `fr1..fr3_m/_f`
  (weekend friends), `man` / `woman` (extras).
- `acting.tsv`: every spoken line with how it is said (like a film director's note),
  what is spoken if different (names are left out: the subtitle still shows them;
  numbers and button words are said as words), and a real sound before (`gasp>`)
  or after (`<laugh`) the line.
- `lines.py`: finds every line in `scripts/scenes_data.gd`, `people.scene(...)` calls
  and the `talk` steps in `scripts/story_data.gd`.
- `make_voices.py`: `jobs`, `record`, `check`, `build` (see the top of the file).
- `voice_post.py`: the checks and the finishing (trim, real sound, light room, loudness, Ogg).
- `recorded.tsv`: what is in `assets/voice/` (key, voice, seconds, line).
- `real_sounds.tsv`: the real laughs, gasps and sighs used (CC0, FSD50K / Freesound ids).

## How the game finds a line

`md5("<voice>|<line>")[:12].ogg`, where `<line>` is the line as written in the data,
with the player's gender words filled in (`{Bro}` becomes `Bro` or `Hey you`) and
`{name}` left as it is. `scripts/voice.gd` (`voice_id`, `clip_path`) does the same.
Change a line's text and its recording is no longer found: record it again
(`tests/voice_clips_test.gd` lists what is missing).

## Recording again

Work folder outside the repo (it holds 4 GB of model and the raw takes):

```
python3 -m venv q && q/bin/pip install torch torchaudio qwen-tts soundfile
# Qwen3-TTS-12Hz-1.7B-VoiceDesign (Apache 2.0) from huggingface.co/Qwen; fetch the files with curl
#   (config.json generation_config.json merges.txt preprocessor_config.json tokenizer_config.json vocab.json
#    speech_tokenizer/{config.json,configuration.json,preprocessor_config.json,model.safetensors} model.safetensors)
#   into WORK/m/Qwen3-TTS-12Hz-1.7B-VoiceDesign
python3 -m venv --system-site-packages ck && ck/bin/pip install sherpa-onnx resemblyzer pyloudnorm soundfile librosa
# WORK/asr: sherpa-onnx-whisper-base.en from github.com/k2-fsa/sherpa-onnx/releases (asr-models)
# WORK/nv: the clips in real_sounds.tsv, from huggingface.co/datasets/Fhrozen/FSD50k (clips/dev or clips/eval)

cd WORK
QWEN_VD=WORK/m/Qwen3-TTS-12Hz-1.7B-VoiceDesign q/bin/python .../make_voices.py record WORK     # ~6.5 s of work per 1 s of voice on 2 cores
ck/bin/python .../make_voices.py check WORK      # prints the lines that need another take
q/bin/python .../make_voices.py record WORK 3    # more takes (only lines without them are recorded; ONLY=key,key limits it)
ck/bin/python .../make_voices.py check WORK && ck/bin/python .../make_voices.py build WORK
```

Then open the project once (`godot --headless --path . --import`) so Godot imports the new `.ogg` files,
and run `--tscript=voice_clips_test`.

The check: Whisper hears every take (all the words, nothing extra); a voice print
(resemblyzer) says how close the take is to that character's usual voice; takes
much longer than the words need are dropped. The best take per line is used.
