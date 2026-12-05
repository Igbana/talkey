# Walkie – P2P walkie talkie (Flutter)

No server, no internet. Phones find each other over Bluetooth + Wi-Fi Direct and form a mesh automatically.

## Deliverables
- https://drive.google.com/file/d/1HVR2ByiWXbmb85Me-Y9BvX5-l_8rMeHN/view?usp=sharing


## How to use
- The radar shows every phone running the app nearby. Green = linked, grey = found but still connecting.
- **Hold the big button** with nothing selected → broadcast to everyone.
- **Tap a dot** (cyan ring) → hold to talk to just that person. Tap it again to go back to everyone.
- Incoming speech shows at the bottom and the sender's dot pulses orange.

## Notes
- Nearby Connections gives presence, not distance or bearing, so dot positions on
  the radar are stable but cosmetic.
- Audio is raw 16 kHz mono PCM in ~100 ms packets: no codec, lowest latency, and
  fine over a local link (~256 kbps per active talker).
- The software is supported only on Android for now

Enjoy, and thank you...
