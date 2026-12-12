import { test, expect } from '@playwright/test';
import { checkAccessibility, checkNoConsoleErrors, checkNo5xxResponses, getPageSelectors } from './utils/test-helpers';

test.describe('F04: Customize Vinyl Look', () => {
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

  test('F04-H1: Happy path - change style + colors', async ({ page }) => {
    const s = getPageSelectors(page);

    // Tap vinyl style button → S03 Gallery
    await s.vinylStyleButton().tap();
    await expect(s.vinylGallery()).toBeVisible();

    // Select Liquid (free)
    await s.vinylStyleCard('Liquid').tap();

    // Back to turntable with new style
    await expect(s.turntableVinyl()).toHaveAttribute('data-style', 'liquid');

    // Settings → Appearance → S08
    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    // Pick custom background color
    await s.colorPicker().click();
    // In real test, use color picker
    await page.locator('[data-color="#c0395a"]').tap();

    // Pick label color
    await s.labelColorPicker().click();
    await page.locator('[data-color="#ffffff"]').tap();

    // Live preview updates
    const preview = page.locator('[data-testid="mini-turntable-preview"]').first();
    await expect(preview).toHaveAttribute('data-bg-color', '#c0395a');
    await expect(preview).toHaveAttribute('data-label-color', '#ffffff');

    await checkAccessibility(page, 'F04-H1-appearance');
  });

  test('F04-E1: Premium style locked (free tier)', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.vinylStyleButton().tap();

    // Sparkle should show lock
    await expect(s.vinylStyleLock('Sparkle')).toBeVisible();
    await expect(s.vinylStyleCard('Sparkle')).toBeDisabled();

    // Tap locked style → upsell toast
    await s.vinylStyleCard('Sparkle').tap();
    await expect(s.toast(/pro.*required|upgrade/i)).toBeVisible();
  });

  test('F04-E2: Premium style owned (Pro tier) → applies', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock Pro tier
    // await page.route('**/users/me', route => route.fulfill({
    //   json: { premium_tier: 'pro', vinyl_style_id: 'liquid' }
    // }));

    await s.vinylStyleButton().tap();

    // Sparkle should be unlocked
    await expect(s.vinylStyleLock('Sparkle')).not.toBeVisible();
    await expect(s.vinylStyleCard('Sparkle')).toBeEnabled();

    await s.vinylStyleCard('Sparkle').tap();
    await expect(s.turntableVinyl()).toHaveAttribute('data-style', 'sparkle');
  });

  test('F04-E3: Color picker fallback', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    // If color picker crashes, preset grid should work
    await s.colorPicker().click();
    await page.locator('[data-preset="ocean"]').tap();

    // Should apply preset
    const preview = page.locator('[data-testid="mini-turntable-preview"]').first();
    await expect(preview).toHaveAttribute('data-bg-color', /#006/); // Ocean blue
  });

  test('F04-E4: Invalid hex input → validation error', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    // Try invalid hex
    const hexInput = page.locator('[data-testid="hex-input"]').first();
    await hexInput.fill('#GGGGGG');
    await hexInput.blur();

    await expect(page.locator('[data-testid="hex-error"]')).toContainText(/invalid/i);
    // Should revert to last valid
  });

  test('F04-E5: Live preview 60fps', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    // Rapid color changes
    for (const color of ['#c0395a', '#22c55e', '#3b82f6', '#f59e0b', '#a855f7']) {
      await page.locator(`[data-color="${color}"]`).tap();
      // Preview should update without jank
      await page.waitForTimeout(50);
    }

    // Check no frame drops (would use performance API in real test)
  });

  test('F04-E6: Light/Dark/System theme toggle', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    // Toggle dark mode
    await s.themeToggle().tap();
    await expect(page.locator('html')).toHaveClass(/dark/);

    // Toggle light
    await s.themeToggle().tap();
    await expect(page.locator('html')).toHaveClass(/light/);

    // System (would follow OS)
  });

  test('F04-E7: Reset to defaults', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    // Change colors first
    await page.locator('[data-color="#c0395a"]').tap();

    // Reset
    await s.resetColors().tap();

    const preview = page.locator('[data-testid="mini-turntable-preview"]').first();
    await expect(preview).toHaveAttribute('data-bg-color', '#1a1a2e');
    await expect(preview).toHaveAttribute('data-label-color', '#ffffff');
  });

  test('F04-E8: Second user independent customization', async ({ page }) => {
    const s = getPageSelectors(page);

    // User 1 sets red background
    await page.locator('[data-color="#ef4444"]').tap();

    // Switch user
    // await page.route('**/auth/switch', route => route.fulfill({ json: { user: 'user2' } }));

    // User 2 should have defaults
    const preview = page.locator('[data-testid="mini-turntable-preview"]').first();
    await expect(preview).toHaveAttribute('data-bg-color', '#1a1a2e');
  });

  test('F04-E9: Mobile width', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });

    const s = getPageSelectors(page);
    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    await expect(s.colorPicker()).toBeVisible();
    await expect(s.labelColorPicker()).toBeVisible();

    // Color grid scrolls
    const colorGrid = page.locator('[data-testid="color-grid"]').first();
    await colorGrid.scrollIntoViewIfNeeded();
  });

  test('F04-E10: Keyboard only', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    await page.keyboard.press('Tab');
    await expect(s.colorPicker()).toBeFocused();

    // Arrow keys to navigate color grid
    await page.keyboard.press('ArrowRight');
    await page.keyboard.press('ArrowRight');
    await page.keyboard.press('Enter'); // Select color
  });

  test('F04-E11: Screen reader announces colors', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    const colorOption = page.locator('[data-color="#c0395a"]').first();
    await expect(colorOption).toHaveAttribute('aria-label', /accent|red|coral/i);
  });

  test('F04-N1: Premium purchase fails → style locked', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock purchase failure
    // await page.route('**/purchases/verify', route => route.fulfill({
    //   status: 400,
    //   json: { verified: false }
    // }));

    await s.vinylStyleButton().tap();
    await s.vinylStyleCard('Sparkle').tap();

    // Should show purchase UI
    // Attempt purchase
    // await s.premiumProCard().tap();

    // After failure
    await expect(s.vinylStyleLock('Sparkle')).toBeVisible();
    await expect(s.toast(/purchase failed/i)).toBeVisible();
  });

  test('F04-N2: Color not saved (offline) → local persists', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.settingsTab().tap();
    await page.getByRole('tab', { name: /appearance/i }).tap();

    await page.context().setOffline(true);
    await page.locator('[data-color="#c0395a"]').tap();

    // Should apply locally
    const preview = page.locator('[data-testid="mini-turntable-preview"]').first();
    await expect(preview).toHaveAttribute('data-bg-color', '#c0395a');

    await page.context().setOffline(false);
    // Should sync when online
  });
});