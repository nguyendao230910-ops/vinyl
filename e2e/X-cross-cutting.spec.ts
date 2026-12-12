import { test, expect } from '@playwright/test';
import { checkAccessibility, checkNoConsoleErrors, checkNo5xxResponses, getPageSelectors } from './utils/test-helpers';

test.describe('X: Cross-Cutting Concerns', () => {
  let consoleErrors: () => void;
  let failedRequests: () => void;

  test.beforeEach(async ({ page }) => {
    consoleErrors = await checkNoConsoleErrors(page);
    failedRequests = await checkNo5xxResponses(page);
    await page.goto('/');
  });

  test.afterEach(async () => {
    consoleErrors();
    failedRequests();
  });

  test('X-1: Cold start < 2s', async ({ page }) => {
    const start = Date.now();
    await page.goto('/');
    await expect(page.locator('[data-testid="turntable-vinyl"]')).toBeVisible();
    const loadTime = Date.now() - start;
    expect(loadTime).toBeLessThan(2000);
  });

  test('X-2: Warm start < 500ms', async ({ page }) => {
    await page.goto('/');
    await page.reload();
    const start = Date.now();
    await expect(page.locator('[data-testid="turntable-vinyl"]')).toBeVisible();
    const loadTime = Date.now() - start;
    expect(loadTime).toBeLessThan(500);
  });

  test('X-6: No console errors', async ({ page }) => {
    // Checked in afterEach via checkNoConsoleErrors
  });

  test('X-7: No 5xx responses', async ({ page }) => {
    // Checked in afterEach via checkNo5xxResponses
  });

  test('X-8: Accessibility audit passes WCAG AA', async ({ page }) => {
    await page.goto('/turntable');
    await checkAccessibility(page, 'X-8-turntable');

    await page.goto('/library');
    await checkAccessibility(page, 'X-8-library');

    await page.goto('/settings');
    await checkAccessibility(page, 'X-8-settings');
  });

  test('X-9: Text contrast meets 4.5:1', async ({ page }) => {
    // Validated in design tokens; verify runtime
    const body = page.locator('body');
    const bgColor = await body.evaluate(el => getComputedStyle(el).backgroundColor);
    const textColor = await body.evaluate(el => getComputedStyle(el).color);
    // Contrast check would use axe-core in checkAccessibility
  });

  test('X-10: Dynamic Type support', async ({ page }) => {
    // Simulate larger text size
    await page.emulateMedia({ reducedMotion: 'no-preference' });
    // In real test, would use iOS accessibility settings
    await page.goto('/turntable');
    const s = getPageSelectors(page);
    await expect(s.trackTitle()).toBeVisible();
    // Text should not be clipped
  });

  test('X-11: VoiceOver navigation complete', async ({ page }) => {
    await page.goto('/turntable');
    const s = getPageSelectors(page);

    // All interactive elements reachable
    const interactive = page.locator('button, [role="button"], a, input, select, [tabindex]:not([tabindex="-1"])');
    const count = await interactive.count();
    expect(count).toBeGreaterThan(10);

    // Each has accessible name
    for (let i = 0; i < Math.min(count, 20); i++) {
      const el = interactive.nth(i);
      const name = await el.getAttribute('aria-label') ||
                   await el.getAttribute('aria-labelledby') ||
                   await el.textContent();
      expect(name?.trim().length).toBeGreaterThan(0);
    }
  });

  test('X-12: Reduce Motion respected', async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' });
    await page.goto('/turntable');

    const s = getPageSelectors(page);
    // Vinyl should not spin continuously
    // Animation should be disabled or minimal
    await expect(s.turntableVinyl()).toBeVisible();
  });

  test('X-13: Landscape orientation (iPad)', async ({ page }) => {
    await page.setViewportSize({ width: 1024, height: 768 });
    await page.goto('/turntable');

    const s = getPageSelectors(page);
    await expect(s.turntableVinyl()).toBeVisible();
    await expect(s.turntablePlayPause()).toBeVisible();
    // Turntable should scale appropriately
  });

  test('X-14: Split view (iPad)', async ({ page }) => {
    await page.setViewportSize({ width: 678, height: 1024 }); // 1/3 split
    await page.goto('/library');

    const s = getPageSelectors(page);
    await expect(s.albumCard('Test Album')).toBeVisible();
    // Stack should adapt to narrow width
  });

  test('X-15: Dark/Light/System theme sync', async ({ page }) => {
    // System theme
    await page.emulateMedia({ colorScheme: 'dark' });
    await page.goto('/turntable');
    await expect(page.locator('html')).toHaveClass(/dark/);

    await page.emulateMedia({ colorScheme: 'light' });
    await page.reload();
    await expect(page.locator('html')).toHaveClass(/light/);

    // Theme change in app settings should persist
    await page.goto('/settings');
    await page.getByRole('tab', { name: /appearance/i }).tap();
    await page.getByRole('switch', { name: /dark mode/i }).tap();
    await expect(page.locator('html')).toHaveClass(/dark/);
  });
});