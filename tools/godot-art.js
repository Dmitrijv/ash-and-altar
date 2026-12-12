// Re-stage native art after changing the workshop painters or installing overrides.
import { once } from 'node:events';
import { copyFile, mkdir } from 'node:fs/promises';
import { chromium } from 'playwright-core';
import { serve } from './server.js';

const destination = 'godot/art/';
await mkdir(destination + 'fonts', { recursive: true });
for (const file of ['title.png', 'heroes.png', 'fonts/cinzel.ttf', 'fonts/jersey10.ttf']) {
  await copyFile('assets/' + file, destination + file);
}

const browser = await chromium.launch({ channel: process.env.BROWSER || 'chrome' });
const server = serve(0);
try {
  await once(server, 'listening');
  const page = await browser.newPage();
  await page.goto('http://127.0.0.1:' + server.address().port + '/artist.html');
  // The workshop populates #file only after loading both installed sheets.
  await page.locator('#file').waitFor();
  for (const tab of ['Actors', 'Terrain']) {
    await page.getByRole('button', { name: tab, exact: true }).click();
    const source = await page.locator('#file').textContent();
    if (!/Built-in|Installed/.test(source)) throw new Error(source);
    const download = page.waitForEvent('download');
    await page.getByRole('button', { name: 'Save sheet' }).click();
    await (await download).saveAs(destination + tab.toLowerCase() + '.png');
    console.log(source);
  }
} finally {
  server.close();
  await browser.close();
}
