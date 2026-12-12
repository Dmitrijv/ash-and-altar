import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { build } from 'esbuild-wasm';

// Keep the game playable from a single local file, without a development server.
async function dataURL(path, type) {
  const contents = await readFile(path);
  return 'data:' + type + ';base64,' + contents.toString('base64');
}

const images = {};
for (const name of ['title', 'heroes', 'sprites', 'terrain']) {
  try {
    images[name] = await dataURL('assets/' + name + '.png', 'image/png');
  } catch (error) {
    if (error.code !== 'ENOENT' || name === 'title' || name === 'heroes') throw error;
  }
}

const { outputFiles } = await build({
  entryPoints: ['src/main.js', 'style.css'], outdir: 'output', write: false,
  bundle: true, format: 'esm', loader: { '.ttf': 'dataurl' },
  define: { 'import.meta.images': JSON.stringify(images) },
});
const script = outputFiles.find(file => file.path.endsWith('.js')).text;
const style = outputFiles.find(file => file.path.endsWith('.css')).text;
const notices = await Promise.all(['cinzel', 'jersey10'].map(name => readFile('assets/fonts/' + name + '.txt', 'utf8')));
const icon = await dataURL('assets/flame.svg', 'image/svg+xml');
const html = (await readFile('index.html', 'utf8'))
  .replace('assets/flame.svg', icon)
  .replace(/ *<link rel="preload"[^>]*>\s*/g, '')
  .replace('<link rel="stylesheet" href="style.css">', () => '<style>' + style + '</style>')
  .replace('<script type="module" src="src/main.js"></script>', () =>
    '<script type="text/plain" id="font-licenses">' + notices.join('\n') + '</script>\n' +
    '<script type="module">' + script + '</script>');

await mkdir('output', { recursive: true });
await writeFile('output/Ash-and-Altar.html', html);
console.log('Built output/Ash-and-Altar.html');
