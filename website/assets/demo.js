const play = document.querySelector('#play');
const preview = document.querySelector('#rehearsal');
const counter = document.querySelector('#count');
const line = document.querySelector('#line');
const script = [line.textContent, 'For me, it began with a walk before sunrise.', 'I took out my phone and pressed record.', 'This is what I saw that morning.'];
let timer;
let position = 0;
let finished = false;
play.hidden = false;
function pause() {
  clearInterval(timer);
  timer = undefined;
  play.textContent = finished ? 'Replay sample ↻' : position ? 'Resume sample ▷' : 'Play sample ▷';
}
function showLine() {
  counter.textContent = String(position + 1).padStart(2, '0') + ' / 04';
  line.textContent = script[position];
}
function start() {
  if (timer) return;
  if (finished) { position = 0; finished = false; showLine(); }
  play.textContent = 'Pause sample Ⅱ';
  timer = setInterval(() => {
    if (position === script.length - 1) { finished = true; pause(); return; }
    position++;
    showLine();
  }, 3300);
}
play.addEventListener('click', () => timer ? pause() : start());
document.querySelector('#try').addEventListener('click', () => { preview.focus(); start(); });
document.addEventListener('visibilitychange', () => { if (document.hidden && timer) pause(); });
