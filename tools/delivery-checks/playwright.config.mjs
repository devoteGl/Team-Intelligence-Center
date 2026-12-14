import { defineConfig } from '@playwright/test';
import { join } from 'node:path';
const output = process.env.TIC_ATTEMPT_DIR || '.';
export default defineConfig({
  testDir: '.', testMatch: 'journey.spec.mjs', timeout: 8000,
  expect: { timeout: 2000 }, retries: 0, workers: 2,
  reporter: [['json', { outputFile: join(output, 'native-report.json') }]],
  outputDir: join(output, 'browser-output'),
  use: { headless: true, actionTimeout: 2500, viewport: { width: 1280, height: 800 },
    trace: 'retain-on-failure', screenshot: 'only-on-failure',
    launchOptions: process.env.TIC_CHROMIUM_PATH ? { executablePath: process.env.TIC_CHROMIUM_PATH } : {},
  },
  projects: [{ name: 'historical' }, { name: 'repaired' }],
});
