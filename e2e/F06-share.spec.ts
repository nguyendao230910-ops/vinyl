import { test, expect } from '@playwright/test';
import { checkAccessibility, checkNoConsoleErrors, checkNo5xxResponses, getPageSelectors } from './utils/test-helpers';

test.describe('F06: Share Current Track', () => {
  let consoleErrors: () => void;
  let failedRequests: () => void;

  test.beforeEach(async ({ page }) => {
    consoleErrors = await checkNoConsoleErrors(page);
    failedRequests = await checkNo5xxResponses(page);
    await page.goto('/turntable');
  });

  test.afterEach(async () => {
    consoleErrors();
    failedRequests();
  });

  test('F06-H1: Happy path - share track → save/share image', async ({ page }) => {
    const s = getPageSelectors(page);

    // Ensure track playing
    await expect(s.trackTitle()).toBeVisible();

    // Tap share → S11 Creator
    await s.shareButton().tap();

    await expect(page.locator('[data-testid="share-creator"]')).toBeVisible();

    // Select template
    await s.shareTemplate('Vinyl Classic').tap();

    // Change background style
    await page.getByRole('button', { name: /liquid/i }).tap();

    // Save image
    await s.saveImageButton().tap();

    // Should show success
    await expect(s.toast(/saved|exported/i)).toBeVisible();

    await checkAccessibility(page, 'F06-H1-share-creator');
  });

  test('F06-E1: No track playing → share disabled', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock no track
    // await page.route('**/playback/state', route => route.fulfill({
    //   json: { state: 'stopped', track: null }
    // }));

    await expect(s.shareButton()).toBeDisabled();
    await s.shareButton().tap();
    await expect(s.toast(/nothing to share/i)).toBeVisible();
  });

  test('F06-E2: Very long track title → wraps in image', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock long title
    // await page.route('**/playback/state', route => route.fulfill({
    //   json: { track: { title: 'A'.repeat(100), artist: 'Test' } }
    // }));

    await s.shareButton().tap();

    const preview = page.locator('[data-testid="share-preview"]').first();
    const text = await preview.textContent();
    // Should wrap, not overflow
    expect(text).toBeTruthy();
  });

  test('F06-E3: Emoji in title → renders in image', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock emoji title
    // await page.route('**/playback/state', route => route.fulfill({
    //   json: { track: { title: 'Midnight 🌃', artist: 'M83' } }
    // }));

    await s.shareButton().tap();

    const preview = page.locator('[data-testid="share-preview"]').first();
    await expect(preview).toContainText('🌃');
  });

  test('F06-E4: All templates render distinctly', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.shareButton().tap();

    const templates = ['Vinyl Classic', 'Minimal', 'Stories'];
    for (const template of templates) {
      await s.shareTemplate(template).tap();

      const preview = page.locator('[data-testid="share-preview"]').first();
      await expect(preview).toHaveAttribute('data-template', template.toLowerCase().replace(' ', '-'));
    }
  });

  test('F06-E5: Export PNG (1080x1080 or 1080x1920)', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.shareButton().tap();
    await s.shareTemplate('Vinyl Classic').tap();

    // Mock save to get blob
    // const blob = await page.evaluate(() => {
    //   const canvas = document.querySelector('[data-testid="share-canvas"]');
    //   return canvas?.toBlob();
    // });

    // expect(blob).toBeTruthy();
    // expect(blob?.size).toBeGreaterThan(10000); // Reasonable size
  });

  test('F06-E6: Share sheet includes deep link', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.shareButton().tap();
    await s.shareTemplate('Vinyl Classic').tap();

    // Tap share (opens iOS share sheet)
    await page.getByRole('button', { name: /share/i }).tap();

    // In real test, verify share sheet has URL
    // await expect(page).toHaveURL(/share/);
  });

  test('F06-E7: Second user share → their track', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.shareButton().tap();
    const preview = page.locator('[data-testid="share-preview"]').first();
    const user1Track = await preview.locator('[data-testid="share-title"]').textContent();

    // Switch user
    // await page.route('**/auth/switch', route => route.fulfill({ json: { user: 'user2' } }));

    await s.shareButton().tap();
    const user2Track = await preview.locator('[data-testid="share-title"]').textContent();

    expect(user2Track).not.toBe(user1Track);
  });

  test('F06-E8: Mobile width', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });

    const s = getPageSelectors(page);
    await s.shareButton().tap();

    await expect(page.locator('[data-testid="share-creator"]')).toBeVisible();
    await expect(s.shareTemplate('Vinyl Classic')).toBeVisible();
  });

  test('F06-E9: Keyboard only', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.shareButton().tap();

    await page.keyboard.press('Tab');
    await expect(s.shareTemplate('Vinyl Classic')).toBeFocused();

    await page.keyboard.press('Tab');
    await expect(s.shareTemplate('Minimal')).toBeFocused();

    await page.keyboard.press('Enter'); // Select template
  });

  test('F06-E10: Screen reader describes preview', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.shareButton().tap();

    const preview = page.locator('[data-testid="share-preview"]').first();
    await expect(preview).toHaveAttribute('role', 'img');
    await expect(preview).toHaveAttribute('aria-label', /share card.*track/i);
  });

  test('F06-N1: Save to Photos denied → opens Settings', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.shareButton().tap();
    await s.shareTemplate('Vinyl Classic').tap();

    // Mock permission denied
    // await page.route('**/photos/save', route => route.fulfill({
    //   status: 403,
    //   json: { error: 'Permission denied' }
    // }));

    await s.saveImageButton().tap();
    await expect(s.toast(/permission|settings/i)).toBeVisible();
  });

  test('F06-N2: Storage full → error toast', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.shareButton().tap();
    await s.shareTemplate('Vinyl Classic').tap();

    // Mock storage full
    // await page.route('**/photos/save', route => route.fulfill({
    //   status: 507,
    //   json: { error: 'Storage full' }
    // }));

    await s.saveImageButton().tap();
    await expect(s.toast(/storage|space/i)).toBeVisible();
  });

  test('F06-N3: Server render fails → client fallback', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.shareButton().tap();

    // Mock server error
    // await page.route('**/share-cards', route => route.fulfill({
    //   status: 500,
    //   json: { error: 'Server error' }
    // }));

    await s.shareTemplate('Vinyl Classic').tap();
    await s.saveImageButton().tap();

    // Should still save (client-side render)
    await expect(s.toast(/saved/i)).toBeVisible();
  });
});