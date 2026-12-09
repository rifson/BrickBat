// Shared by the animated GIFs (render-demo.js, render-features.js): a storyboard of frames built
// from the fictional screens of render-screenshots.js, rendered with Playwright, then turned into
// a GIF with ffmpeg - and gifsicle if it is there to shrink it (losslessly, about ten times).
const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { line, CURSOR, html, width } = require('./render-screenshots.js');

const COLS = 100;
const ROWS = 30;   // the window's height in lines; longer output scrolls, as in a real console
const RHYTHM = [55, 70, 50, 85, 60, 45, 75, 65, 50, 90];   // ms per typed key, for a human feel

// ---- screens, as the script prints them --------------------------------------
const lastLine = (lines, last) => [...lines.slice(0, -1), last];
const choose = (key) => line(`   Choose: ${key}`);   // choice echoes the key that was pressed
const typing = (prompt, text, cursor = true) => line(prompt + text, ...(cursor ? [CURSOR] : []));

// ---- storyboard --------------------------------------------------------------
const story = () => {
  const shots = [];
  const show = (lines, ms, caption, key) => shots.push({ lines, ms, caption, key });
  // a long pause with the cursor blinking, like a real console
  const hold = (lines, ms, caption) => {
    if (!lines.flat().includes(CURSOR)) return show(lines, ms, caption);
    const off = lines.map((l) => l.map((s) => (s === CURSOR ? { c: 'cursor off', t: '' } : s)));
    const n = Math.max(1, Math.round(ms / 530));   // equal blinks, no slivers at the end
    for (let i = 0; i < n; i++) show(i % 2 ? off : lines, Math.round(ms / n), caption);
  };
  // one frame per key typed
  const type = (text, frame, caption, speed = 1) =>
    [...text].forEach((_, i) => show(frame(text.slice(0, i + 1)), Math.round(RHYTHM[i % RHYTHM.length] * speed), caption));
  return { shots, show, hold, type };
};

// ---- render --------------------------------------------------------------------
// gif and mp4 are paths, either may be left out. rows and cols are the window's size in characters
const render = async (shots, { gif, mp4, rows = ROWS, cols = COLS } = {}) => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'brickbat-demo-'));
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 2, viewport: { width: 1200, height: 1000 } });
  const list = [];
  const seen = new Map();
  for (const [i, s] of shots.entries()) {
    if (width(s.lines) > cols - 2) throw new Error(`frame ${i} is wider than ${cols - 2} columns`);
    const lines = s.lines.slice(-rows);   // what fits in the window: the newest lines
    const doc = html(lines, cols, { flat: true, rows, caption: s.caption, key: s.key });
    let file = seen.get(doc);
    if (!file) {
      file = path.join(tmp, `f${String(i).padStart(3, '0')}.png`);
      await page.setContent(doc);
      await page.evaluate(() => document.fonts.ready);
      await (await page.$('.win')).screenshot({ path: file, omitBackground: true });
      seen.set(doc, file);
    }
    list.push(`file '${file}'`, `duration ${s.ms / 1000}`);
  }
  await browser.close();
  // ffmpeg's concat demuxer needs the last file once more for its duration to count
  list.push(list[list.length - 2]);
  const txt = path.join(tmp, 'frames.txt');
  fs.writeFileSync(txt, list.join('\n') + '\n');
  const input = ['-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', txt];
  if (gif) {
    // rendered at 2x and scaled down smoothly, so line-drawing characters join up. A wider
    // window makes a wider GIF, with letters of the same size
    execFileSync('ffmpeg', [...input, '-filter_complex',
      `format=rgba,scale=${Math.round(1120 * cols / COLS)}:-1:flags=lanczos,split[a][b];[a]palettegen=reserve_transparent=1:stats_mode=full[p];[b][p]paletteuse=dither=none:alpha_threshold=128`,
      '-fps_mode', 'vfr', '-loop', '0', gif]);
    try {
      execFileSync('gifsicle', ['-O3', '--batch', gif]);
    } catch {
      console.log('gifsicle not found - the GIF is not optimised');
    }
    console.log('wrote', gif, `${(fs.statSync(gif).size / 1024).toFixed(0)} KB`);
  }
  if (mp4) {
    execFileSync('ffmpeg', [...input, '-filter_complex',
      'color=c=0x1b1d22:s=1920x1080:r=30[bg];[0:v]format=rgba,scale=-1:960:flags=lanczos[w];[bg][w]overlay=(W-w)/2:(H-h)/2:shortest=1,format=yuv420p',
      '-r', '30', '-c:v', 'libx264', '-crf', '18', '-preset', 'slow', '-movflags', '+faststart', mp4]);
    console.log('wrote', mp4, `${(fs.statSync(mp4).size / 1024).toFixed(0)} KB`);
  }
  fs.rmSync(tmp, { recursive: true, force: true });
  console.log(`${shots.length} frames, ${(shots.reduce((n, s) => n + s.ms, 0) / 1000).toFixed(1)} s`);
};

module.exports = { COLS, ROWS, RHYTHM, lastLine, choose, typing, story, render };
