# Decode any Telegram audio to 16 kHz mono, then run whisper.cpp (pywhispercpp) locally. Prints only the text.
import os, subprocess, sys, tempfile, wave

def to_pcm(path):
    import numpy as np
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    try:  # 1) macOS built-in converter
        if os.environ.get("TRANSCRIBE_NO_AFCONVERT"): raise RuntimeError("skip")
        r = subprocess.run(["/usr/bin/afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", path, tmp],
                           capture_output=True, timeout=120)
        if r.returncode == 0 and os.path.getsize(tmp) > 44:
            with wave.open(tmp, "rb") as w:
                return np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
    except Exception:
        pass
    finally:
        try: os.unlink(tmp)
        except OSError: pass
    import av  # 2) fallback: bundled FFmpeg libraries
    out = []
    with av.open(path) as c:
        rs = av.AudioResampler(format="s16", layout="mono", rate=16000)
        for frame in c.decode(audio=0):
            for f in rs.resample(frame):
                out.append(f.to_ndarray().reshape(-1))
    return np.concatenate(out).astype(np.float32) / 32768.0

def main():
    path, model = sys.argv[1], sys.argv[2]
    try:
        pcm = to_pcm(path)
    except Exception as e:
        print(f"DECODE_FAILED: {e}"); sys.exit(5)
    if len(pcm) < 1600:
        print("EMPTY_AUDIO"); sys.exit(5)
    from pywhispercpp.model import Model
    devnull = os.open(os.devnull, os.O_WRONLY); saved = os.dup(2); os.dup2(devnull, 2)   # hide whisper.cpp logs
    try:
        m = Model(model, n_threads=min(8, os.cpu_count() or 4), print_progress=False, print_realtime=False)
        segs = m.transcribe(pcm, language="auto")
    except Exception as e:
        os.dup2(saved, 2); print(f"TRANSCRIBE_FAILED: {e}"); sys.exit(5)
    print(" ".join(s.text.strip() for s in segs).strip(), flush=True)
    os._exit(0)   # skip whisper.cpp teardown logs

main()
