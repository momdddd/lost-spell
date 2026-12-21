"""Offline smoke test for the compiled Windows helper. No microphone access."""
import argparse
from pathlib import Path
import subprocess
import tempfile
import wave

import numpy as np
from scipy.signal import resample_poly

ACTIVE = ["вейкапиус", "спидариус", "трансириус"]
INACTIVE = ["ха ден дык", "ха ден дък", "инвизиус", "фризиус", "ревалиус"]
CONTROLS = [
    "магия", "сириус", "транс", "спи", "пиус", "давай сюда", "выпей отвар",
    "дарий", "кристалл", "вей", "привет сириус", "спид", "я сплю", "раз два три",
    "трансформация", "левитация", "ускорение", "мухомор", "привет", "мама мыла раму",
    "я бегу", "гриб", "мухоморка", "собери цветок", "колокол", "смотри наверх",
    "камень", "левый", "ускоряйся", "иди сюда", "один два три", "превращение", "эхо",
    "беги", "левитация ускорение", "спи спокойно",
]


def synthesize(folder, phrase, speed, index):
    wav = folder / "sample.wav"
    subprocess.run(["espeak-ng", "-v", "ru", "-s", str(speed), "-w", str(wav), phrase], check=True)
    with wave.open(str(wav)) as f:
        assert f.getnchannels() == 1 and f.getsampwidth() == 2
        samples = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2")
        sound = resample_poly(samples.astype("f"), 16000, f.getframerate())
    path = folder / f"{index}.raw"
    np.pad(sound, (3500, 2000)).astype("<i2").tofile(path)
    return str(path.relative_to(folder.parent))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--wine", help="Path to Wine on Linux")
    args = parser.parse_args()
    runtime = Path(__file__).resolve().parents[1] / "voice" / "runtime"
    command = ([args.wine] if args.wine else []) + [str(runtime / "LostVoice.exe"), "--check"]
    inputs = [(word, speed) for word in ACTIVE + INACTIVE + CONTROLS for speed in (128, 158, 190)]
    with tempfile.TemporaryDirectory(dir=runtime) as temp:
        files = [synthesize(Path(temp), word, speed, i) for i, (word, speed) in enumerate(inputs)]
        codes = subprocess.check_output(command + files, cwd=runtime).decode("ascii")
    if len(codes) != len(inputs):
        raise SystemExit("Incomplete response")
    failures = 0
    for (word, speed), code in zip(inputs, codes):
        expected = str(ACTIVE.index(word) + 1) if word in ACTIVE else "0"
        if code != expected:
            failures += 1
            print(word, speed, "expected", expected, "got", code)
    print(f"{len(inputs)-failures}/{len(inputs)} synthetic speech samples")
    raise SystemExit(int(failures > 0))


if __name__ == "__main__":
    main()
