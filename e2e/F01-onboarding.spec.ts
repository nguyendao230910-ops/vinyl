import { test, expect } from '@playwright/test';
import { checkAccessibility, checkNoConsoleErrors, checkNo5xxResponses, getPageSelectors, pullToRefresh } from './utils/test-helpers';

test.describe('F01: First-time Setup', () => {
  let consoleErrors: () => void;
  let failedRequests: () => void;

  test.beforeEach(async ({ page }) => {
    consoleErrors = await checkNoConsoleErrors(page);
    failedRequests = await checkNo5xxResponses(page);
    // Navigate to app (in real test, this would be the iOS simulator URL)
    await page.goto('/');
  });

  test.afterEach(async () => {
    consoleErrors();
    failedRequests();
  });

  test('F01-H1: Happy path - Apple Music connect → Turntable', async ({ page }) => {
    const s = getPageSelectors(page);

    // S01: Onboarding visible
    await expect(s.onboardingWelcome()).toBeVisible();
    await expect(s.onboardingAppleMusicBtn()).toBeVisible();
    await expect(s.onboardingSpotifyBtn()).toBeVisible();

    // Tap Apple Music
    await s.onboardingAppleMusicBtn().tap();

    // Mock: In real test, handle MusicKit auth prompt
    // await page.waitForURL(/turntable/);

    // S02: Turntable with track playing
    await expect(s.turntableVinyl()).toBeVisible();
    await expect(s.trackTitle()).toBeVisible();
    await expect(s.trackArtist()).toBeVisible();
    await expect(s.turntablePlayPause()).toBeVisible();

    // Accessibility
    await checkAccessibility(page, 'F01-H1-turntable');
  });

  test('F01-E1: Deny permission → fallback UI', async ({ page }) => {
    const s = getPageSelectors(page);

    // Simulate denied permission (would need mock in real test)
    // await page.route('**/auth/apple-music', route => route.fulfill({ status: 401 }));

    await s.onboardingAppleMusicBtn().tap();

    // Should show permission required UI
    await expect(s.onboardingWelcome()).toContainText(/permission|denied/i);
    // Should have "Open Settings" CTA
    const openSettingsBtn = page.getByRole('button', { name: /open settings|settings/i });
    await expect(openSettingsBtn).toBeVisible();
  });

  test('F01-E2: No library → empty state with CTA', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock empty library response
    // await page.route('**/library/albums', route => route.fulfill({ json: { albums: [] } }));

    await s.onboardingAppleMusicBtn().tap();
    // Wait for turntable, then navigate to library
    await s.libraryTab().tap();

    // S04: Empty state
    await expect(s.emptyState()).toBeVisible();
    await expect(page.getByRole('button', { name: /browse|connect/i })).toBeVisible();
  });

  test('F01-E3: Slow network → loading state with timeout', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock slow response
    // await page.route('**/auth/apple-music', async route => {
    //   await new Promise(r => setTimeout(r, 6000));
    //   route.fulfill({ json: { error: 'timeout' } });
    // });

    await s.onboardingAppleMusicBtn().tap();

    // Loading spinner visible
    await expect(s.onboardingLoading()).toBeVisible();

    // After timeout, retry toast
    // await expect(s.toast(/timeout|retry/i)).toBeVisible();
  });

  test('F01-E4: Offline → demo mode available', async ({ page }) => {
    const s = getPageSelectors(page);

    // Set offline
    await page.context().setOffline(true);

    await expect(s.onboardingDemoBtn()).toBeVisible();

    await page.context().setOffline(false);
  });

  test('F01-E5: Back button during loading → returns to picker', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.onboardingAppleMusicBtn().tap();
    await expect(s.onboardingLoading()).toBeVisible();

    // Simulate back (would be swipe back on iOS)
    await page.goBack();

    await expect(s.onboardingAppleMusicBtn()).toBeVisible();
    await expect(s.onboardingSpotifyBtn()).toBeVisible();
  });

  test('F01-E9: Very long track title → truncated with ellipsis', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock track with long title
    // await page.route('**/library/albums', route => route.fulfill({
    //   json: { albums: [{ title: 'A'.repeat(100), artist: 'Test' }] }
    // }));

    await s.onboardingAppleMusicBtn().tap();

    const title = s.trackTitle();
    await expect(title).toBeVisible();
    // Check truncation (CSS text-overflow: ellipsis)
    const titleText = await title.textContent();
    expect(titleText!.length).toBeLessThan(100);
  });

  test('F01-E10: Emoji/accented track title → renders correctly', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock track with emoji
    // await page.route('**/library/albums', route => route.fulfill({
    //   json: { albums: [{ title: 'Midnight 🌃 Cité', artist: 'M83' }] }
    // }));

    await s.onboardingAppleMusicBtn().tap();

    await expect(s.trackTitle()).toContainText('🌃');
    await expect(s.trackTitle()).toContainText('Cité');
  });

  test('F01-E11: Keyboard only navigation', async ({ page }) => {
    const s = getPageSelectors(page);

    // Tab to Apple Music button
    await page.keyboard.press('Tab');
    await expect(s.onboardingAppleMusicBtn()).toBeFocused();

    // Enter to activate
    await page.keyboard.press('Enter');

    // Should navigate (mocked)
  });

  test('F01-E12: Screen reader labels', async ({ page }) => {
    const s = getPageSelectors(page);

    await expect(s.onboardingAppleMusicBtn()).toHaveAttribute('aria-label', /apple music/i);
    await expect(s.onboardingSpotifyBtn()).toHaveAttribute('aria-label', /spotify/i);
    await expect(s.onboardingDemoBtn()).toHaveAttribute('aria-label', /demo/i);
  });

  test('F01-E13: Mobile width (390px)', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });

    const s = getPageSelectors(page);
    await expect(s.onboardingAppleMusicBtn()).toBeVisible();
    await expect(s.onboardingSpotifyBtn()).toBeVisible();

    // No horizontal scroll
    const bodyWidth = await page.evaluate(() => document.body.scrollWidth);
    expect(bodyWidth).toBeLessThanOrEqual(390);
  });

  test('F01-E14: Double tap Continue → single auth request', async ({ page }) => {
    const s = getPageSelectors(page);

    let authCount = 0;
    // await page.route('**/auth/apple-music', route => {
    //   authCount++;
    //   route.fulfill({ json: { session: 'mock' } });
    // });

    await s.onboardingAppleMusicBtn().tap();
    await s.onboardingAppleMusicBtn().tap(); // Double tap

    expect(authCount).toBe(1);
  });

  test('F01-N1: Invalid MusicKit token → error toast', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock invalid token response
    // await page.route('**/auth/apple-music', route => route.fulfill({
    //   status: 401,
    //   json: { error: 'Invalid token' }
    // }));

    await s.onboardingAppleMusicBtn().tap();

    await expect(s.errorToast()).toContainText(/authentication failed|invalid token/i);
  });

  test('F01-N2: Network error during sync → retry toast', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock network error
    // await page.route('**/library/albums', route => route.abort('failed'));

    await s.onboardingAppleMusicBtn().tap();
    await s.libraryTab().tap();

    await expect(s.retryButton()).toBeVisible();
    await expect(s.toast(/sync failed|retry/i)).toBeVisible();
  });
});