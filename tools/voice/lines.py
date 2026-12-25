"""Every line Wildmap can speak with an acted voice: (where, speaker token, text). From the scenes in scripts/scenes_data.gd, people.scene(...) calls with literal lines, and the mission talk steps in scripts/story_data.gd."""
import re,json,sys,collections,glob
import os
W=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','scripts')+'/'
src=open(W+'scenes_data.gd').read()
S=r'"((?:[^"\\]|\\.)*)"'
def scene_lines():
  out=[]
  # scenes: split at top-level keys  "name": {"set":
  for m in re.finditer(r'\n\t"(\w+)": \{"set"',src):
      st=m.start(); nx=src.find('\n\t"',st+5)
      while nx!=-1 and not re.match(r'\n\t"\w+": \{',src[nx:nx+60]): nx=src.find('\n\t"',nx+5)
      body=src[st: nx if nx!=-1 else len(src)]
      cm=re.search(r'"cast": \[([^\]]*)\]',body); cast=re.findall(S,cm[1]) if cm else []
      lm=body.find('"lines"')
      if lm<0: continue
      for w,t in re.findall(r'\[\s*(-?\d+)\s*,\s*'+S+r'\s*\]',body[lm:]):
          w=int(w); out.append((m[1], cast[w] if 0<=w<len(cast) else 'narrator', t))
  # people.scene(kind, id, [[..]]) in other scripts
  for f in glob.glob(W+'*.gd'):
      for line in open(f):
          if 'people.scene(' in line and '[[' in line:
              k=re.search(r'scene\("(\w+)",\s*([^,]+),',line)
              for w,t in re.findall(r'\[\s*(-?\d+)\s*,\s*'+S,line):
                  out.append(('call:'+f.split('/')[-1]+':'+(k[1] if k else '?'), 'idx'+w, t))
  # mission talk lines: ["talk", who, text] in story_data.gd ("me" is you, "" is narration)
  sd=open(W+'story_data.gd').read()
  for who,t in re.findall(r'\["talk",\s*"(\w*)",\s*'+S+r'\s*\]',sd):
      out.append(('mission', {'me':'you','':'narrator'}.get(who,who), t))
  for t in re.findall(r'\["talk",\s*id,\s*'+S+r'\s*\]',sd):   # the partner story: said by whoever you date
      out.append(('mission', 'partner', t))
  return [(a,b,t.replace('\\"','"')) for a,b,t in out]
