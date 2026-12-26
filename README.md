# hit-sounds

One PowerShell script that synthesizes impact sounds: ice, shield, thunder, fire, glass, sword. No samples, so there is nothing to license.

![Three hits as a waveform](example.png)

Listen to `example.mp3`: ice, shield and thunder in 8 seconds.

## Try it

```powershell
.\sound.ps1 -Out sound.wav -Seconds 8 -Cues "strike,0.3,1,2.4;bash,3,3.6,4.8;storm,5.4,6.2,7.4"
```

Every cue is `kind,raise,hit,fade` in seconds. `hit` is the frame of the impact divided by the frame rate.

- `strike`: heavy hit, then crystals
- `bash`: wooden shield and a whoosh
- `storm`: lightning, then a hit on the ground
- `fire`, `flask`: whirl of flames, breaking glass
- `slash`, `cuts`, `leap`: sword

Add it to a video with `-Video in.mp4 -VideoOut out.mp4` (needs ffmpeg). `-Steps "2.4,2.6"` adds footsteps, `-Typing "1.2,3.4"` adds keyboard clicks. The same settings always give the same sound. Runs in Windows PowerShell 5.1.

If Windows says that running scripts is disabled, start it like this:

```powershell
powershell -ExecutionPolicy Bypass -File sound.ps1 -Out sound.wav -Seconds 3 -Cues "strike,0.3,1,2.4"
```

## The set

Start here: [character-starter](https://github.com/Flindar/character-starter), a simple viking and a plague doctor, one command to a finished video

1. [blender-shapes](https://github.com/Flindar/blender-shapes): build a detailed object from Python
2. [blender-hand](https://github.com/Flindar/blender-hand): a realistic hand that holds something
3. [impact-fx](https://github.com/Flindar/impact-fx): ice, shockwave, sparks and lightning
4. [mouse-orbit](https://github.com/Flindar/mouse-orbit): turn any model like a person with a mouse
5. [parallel-render](https://github.com/Flindar/parallel-render): render with several Blender processes, stop and resume
6. [studio-hud](https://github.com/Flindar/studio-hud): put it inside a 3D editor panel
7. [hit-sounds](https://github.com/Flindar/hit-sounds): make the sound
8. [html-to-mp4](https://github.com/Flindar/html-to-mp4): turn the page into a video

This is a cleaned up, simplified version of the code behind the character videos on [@8Flindar8](https://x.com/8Flindar8). It was written with Claude. The full characters from the videos are not included.

MIT license.
