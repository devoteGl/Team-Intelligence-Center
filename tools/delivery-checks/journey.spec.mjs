import { test, expect } from '@playwright/test';
import { mkdtemp, rm, readFile, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import axe from 'axe-core';
import { startFixture } from './fixture.mjs';

let directory, app;
test.beforeEach(async ({}, info) => {
  directory = await mkdtemp(join(tmpdir(), 'tic-case-'));
  app = await startFixture(info.project.name, directory);
});
test.afterEach(async ({ page }, info) => {
  try {
    await info.attach('actual-page', { body: await page.screenshot({ fullPage: true }), contentType: 'image/png' });
  } finally { await app.close(); await rm(directory, { recursive: true, force: true }); }
});

test('H1 failed case remains reachable after leaving and reentering', async ({ page }) => {
  await page.goto(app.url + '/?view=jobs');
  await page.reload();
  await page.getByRole('link', { name: 'View original case' }).click();
  await expect(page.getByRole('textbox', { name: 'Title' })).toHaveValue('Original case');
  await page.getByRole('button', { name: 'Retry production' }).click();
  await expect(page.getByRole('status')).toContainText('retained draft');
});
test('H2 redesign preserves existing search preview and download capabilities', async ({ page }) => {
  await page.goto(app.url + '/?view=assets');
  await expect(page.getByRole('textbox', { name: 'Search assets' })).toBeVisible();
  await page.getByRole('button', { name: 'Preview asset' }).click();
  await expect(page.getByRole('status')).toHaveText('Original asset preview');
  await expect(page.getByRole('link', { name: 'Download export' })).toBeVisible();
});
test('H3 list and detail agree on package eligibility', async ({ page }) => {
  await page.goto(app.url + '/?view=jobs');
  const list = await page.getByTestId('list-eligibility').innerText();
  await page.goto(app.url + '/?view=case');
  await expect(page.getByTestId('detail-eligibility')).toHaveText(list);
});
test('S1 successful save survives browser reload and is stored on disk', async ({ page }) => {
  await page.goto(app.url + '/?view=case');
  await page.getByRole('textbox', { name: 'Title' }).fill('Updated case');
  await page.getByRole('button', { name: 'Save title' }).click();
  await expect(page.getByRole('status')).toHaveText('Saved');
  await page.reload();
  await expect(page.getByRole('textbox', { name: 'Title' })).toHaveValue('Updated case');
  expect(JSON.parse(await readFile(app.statePath, 'utf8')).title).toBe('Updated case');
});
test('S2 downloadable artifact contains the expected business output', async ({ page }) => {
  await page.goto(app.url + '/?view=assets');
  const download = page.waitForEvent('download');
  await page.getByRole('link', { name: 'Download export' }).click();
  const result = await download;
  expect(await result.failure()).toBeNull();
  expect(await readFile(await result.path(), 'utf8')).toBe('title\nOriginal case\n');
});
test('S3 interactive control has an accessible name', async ({ page }) => {
  await page.goto(app.url + '/?view=assets');
  await page.addScriptTag({ content: axe.source });
  const result = await page.evaluate(async () => window.axe.run(document, { runOnly: { type: 'rule', values: ['button-name'] } }));
  expect(result.incomplete).toEqual([]);
  expect(result.violations).toEqual([]);
});
test('C1 unchanged read-only behavior remains available', async ({ request }) => {
  const result = await request.get(app.url + '/api/job');
  expect(result.status()).toBe(200);
  expect((await result.json()).title).toBe('Original case');
});
test('C2 a complete package is eligible in both list and detail', async ({ page }) => {
  const current = JSON.parse(await readFile(app.statePath, 'utf8'));
  await writeFile(app.statePath, JSON.stringify({ ...current, status: 'completed', packageReady: true }));
  await page.goto(app.url + '/?view=jobs');
  await expect(page.getByTestId('list-eligibility')).toHaveText('Package ready');
  await page.goto(app.url + '/?view=case');
  await expect(page.getByTestId('detail-eligibility')).toHaveText('Package ready');
});
