import { defineConfig, devices } from '@playwright/test';

export default defineConfig({
  testDir: './e2e',
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: process.env.CI ? 1 : undefined,
  reporter: 'html',
  use: {
    baseURL: 'http://localhost:3000', // For web preview if available
    trace: 'on-first-retry',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
  },
  projects: [
    {
      name: 'chromium',
      use: { ...devices['Desktop Chrome'] },
    },
    {
      name: 'mobile-safari',
      use: { ...devices['iPhone 15 Pro'] },
    },
    // iOS Simulator via Appium (requires separate setup)
    // {
    //   name: 'ios-simulator',
    //   use: {
    //     ...devices['iPhone 15 Pro'],
    //     // Appium capabilities would go here
    //   },
    // },
  ],
  webServer: {
    command: 'cd .. && python3 -m http.server 3000', // Placeholder for web preview
    url: 'http://localhost:3000',
    reuseExistingServer: !process.env.CI,
    timeout: 120000,
  },
  expect: {
    toHaveScreenshot: { threshold: 0.2 },
  },
});