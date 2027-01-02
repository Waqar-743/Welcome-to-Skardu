/** The co-driver and the announcer: one voice at a time, never over each other; old news is dropped. */
const GAP = .12;                 // s of quiet between two calls
const STALE = 1.4;               // s: a pace note that had to wait longer is no longer true

export class Speech {
  private readonly queue: { name: string; at: number }[] = [];
  private busyUntil = 0; private current: AudioBufferSourceNode | null = null;
  private readonly ac: BaseAudioContext; private readonly out: AudioNode; private readonly bank: Map<string, AudioBuffer>;
  /** What was said and when; read by the offline test. */
  readonly said: { name: string; at: number; until: number }[] = [];
  constructor(ac: BaseAudioContext, out: AudioNode, bank: Map<string, AudioBuffer>) { this.ac = ac; this.out = out; this.bank = bank; }

  /** A pace note: waits for its turn, at most two waiting, the newest wins. */
  note(name: string): void {
    if (!this.bank.has(name)) return;
    this.queue.push({ name, at: this.ac.currentTime }); if (this.queue.length > 2) this.queue.shift();
    this.update();
  }
  /** Praise and remarks: only when nothing else is said or waiting. */
  remark(name: string): void { if (!this.queue.length && this.ac.currentTime >= this.busyUntil + .6) this.note(name); }

  update(): void {
    const t = this.ac.currentTime; if (t < this.busyUntil) return;
    while (this.queue.length) {
      const next = this.queue.shift()!; if (t - next.at > STALE) continue;
      const buffer = this.bank.get(next.name)!, src = this.ac.createBufferSource(); src.buffer = buffer; src.connect(this.out); src.start(t);
      this.current = src; this.busyUntil = t + buffer.duration + GAP;
      this.said.push({ name: next.name, at: t, until: t + buffer.duration }); if (this.said.length > 32) this.said.shift();
      return;
    }
  }
  clear(): void { this.queue.length = 0; this.busyUntil = 0; this.current?.stop(); this.current = null; }
}
