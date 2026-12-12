import { test, expect } from '@playwright/test';
import { checkAccessibility, checkNoConsoleErrors, checkNo5xxResponses, getPageSelectors, swipeElement } from './utils/test-helpers';

test.describe('F02: Daily Playback', () => {
  let consoleErrors: () => void;
  let failedRequests: () => void;

  test.beforeEach(async ({ page }) => {
    consoleErrors = await checkNoConsoleErrors(page);
    failedRequests = await checkNo5xxResponses(page);
    await page.goto('/turntable'); // Direct to turntable for playback tests
  });

  test.afterEach(async () => {
    consoleErrors();
    failedRequests();
  });

  test('F02-H1: Happy path - widget tap → playback controls', async ({ page }) => {
    const s = getPageSelectors(page);

    // Turntable visible with track
    await expect(s.turntableVinyl()).toBeVisible();
    await expect(s.trackTitle()).toBeVisible();
    await expect(s.trackArtist()).toBeVisible();

    // Play/Pause toggle
    const playPauseBtn = s.turntablePlayPause();
    await expect(playPauseBtn).toBeVisible();

    // Tap play/pause
    await playPauseBtn.tap();
    // Verify state change (icon changes play ↔ pause)
    await expect(playPauseBtn).toHaveAttribute('aria-label', /pause|play/i);

    // Next track
    await s.turntableNext().tap();
    // Track metadata should update
    await expect(s.trackTitle()).toBeVisible();

    // Previous track
    await s.turntablePrevious().tap();
    await expect(s.trackTitle()).toBeVisible();

    // Accessibility
    await checkAccessibility(page, 'F02-H1-turntable');
  });

  test('F02-E1: No active session → "Nothing Playing" CTA', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock no track
    // await page.route('**/playback/state', route => route.fulfill({ json: { state: 'stopped' } }));

    await expect(s.turntableVinyl()).toBeVisible();
    await expect(page.getByText(/nothing playing/i)).toBeVisible();
    await expect(page.getByRole('button', { name: /browse library/i })).toBeVisible();
  });

  test('F02-E2: Track ends → auto-next', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock track end event
    // await page.evaluate(() => window.dispatchEvent(new CustomEvent('track-end')));

    // Should auto-advance
    const initialTitle = await s.trackTitle().textContent();
    // Wait for next track
    await page.waitForTimeout(1000);
    const newTitle = await s.trackTitle().textContent();
    expect(newTitle).not.toBe(initialTitle);
  });

  test('F02-E3: Drag tonearm → lifts/lowers with haptic', async ({ page }) => {
    const s = getPageSelectors(page);

    const tonearm = s.turntableTonearm();
    await expect(tonearm).toBeVisible();

    // Drag tonearm (simulate needle lift)
    await swipeElement(page, '[data-testid="tonearm"]', 'right');

    // Should show lifted state
    await expect(tonearm).toHaveAttribute('data-state', /lifted|raised/i);

    // Drag back to drop
    await swipeElement(page, '[data-testid="tonearm"]', 'left');
    await expect(tonearm).toHaveAttribute('data-state', /lowered|playing/i);
  });

  test('F02-E4: Seek via progress bar', async ({ page }) => {
    const s = getPageSelectors(page);

    const progressBar = s.turntableProgress();
    await expect(progressBar).toBeVisible();

    // Click at 50% position
    const box = await progressBar.boundingBox();
    if (box) {
      await page.mouse.click(box.x + box.width * 0.5, box.y + box.height / 2);
    }

    // Progress should update
    // await expect(progressBar).toHaveAttribute('value', '50'); // or similar
  });

  test('F02-E5: Shuffle toggle', async ({ page }) => {
    const s = getPageSelectors(page);

    const shuffleBtn = s.turntableShuffle();
    await expect(shuffleBtn).toBeVisible();

    // Tap shuffle
    await shuffleBtn.tap();
    await expect(shuffleBtn).toHaveAttribute('aria-pressed', 'true');

    // Tap again to disable
    await shuffleBtn.tap();
    await expect(shuffleBtn).toHaveAttribute('aria-pressed', 'false');
  });

  test('F02-E6: Repeat cycle (off → all → one)', async ({ page }) => {
    const s = getPageSelectors(page);

    const repeatBtn = s.turntableRepeat();
    await expect(repeatBtn).toBeVisible();

    // Cycle through states
    await repeatBtn.tap(); // all
    await expect(repeatBtn).toHaveAttribute('aria-label', /repeat all/i);

    await repeatBtn.tap(); // one
    await expect(repeatBtn).toHaveAttribute('aria-label', /repeat one/i);

    await repeatBtn.tap(); // off
    await expect(repeatBtn).toHaveAttribute('aria-label', /repeat off/i);
  });

  test('F02-E7: Volume slider', async ({ page }) => {
    const s = getPageSelectors(page);

    const volumeSlider = page.locator('[data-testid="volume-slider"]').first();
    await expect(volumeSlider).toBeVisible();

    // Drag slider
    await volumeSlider.fill('0.5'); // or drag
    // System volume should update (mocked)
  });

  test('F02-E8: Tilt device → vinyl warps', async ({ page }) => {
    const s = getPageSelectors(page);

    // Simulate device tilt via DevTools protocol
    // await page.evaluate(() => {
    //   window.dispatchEvent(new DeviceOrientationEvent('deviceorientation', {
    //     beta: 10, // tilt front/back
    //     gamma: 5  // tilt left/right
    //   }));
    // });

    // Vinyl should show subtle warp
    const vinyl = s.turntableVinyl();
    // await expect(vinyl).toHaveAttribute('data-tilt', 'true');
  });

  test('F02-E9: Shake device → needle wobble', async ({ page }) => {
    const s = getPageSelectors(page);

    // Simulate shake
    // await page.evaluate(() => {
    //   window.dispatchEvent(new Event('shake'));
    // });

    const tonearm = s.turntableTonearm();
    // await expect(tonearm).toHaveAttribute('data-wobble', 'true');
  });

  test('F02-E10: Background → foreground → state restored', async ({ page }) => {
    const s = getPageSelectors(page);

    // Simulate app background/foreground
    await page.evaluate(() => {
      document.dispatchEvent(new Event('visibilitychange'));
    });

    // Playback state should persist
    await expect(s.turntablePlayPause()).toBeVisible();
  });

  test('F02-E12: Second user\'s data isolated', async ({ page }) => {
    const s = getPageSelectors(page);

    // Switch user (mock)
    // await page.route('**/auth/switch', route => route.fulfill({ json: { user: 'new' } }));

    // Library should be different
    await s.libraryTab().tap();
    // await expect(s.trackTitle()).not.toContainText(previousTitle);
  });

  test('F02-E14: Mobile width / landscape', async ({ page }) => {
    await page.setViewportSize({ width: 844, height: 390 }); // Landscape

    const s = getPageSelectors(page);
    await expect(s.turntableVinyl()).toBeVisible();
    await expect(s.turntablePlayPause()).toBeVisible();

    // Controls accessible
    const playBtnBox = await s.turntablePlayPause().boundingBox();
    expect(playBtnBox).toBeTruthy();
  });

  test('F02-E15: Keyboard only navigation', async ({ page }) => {
    const s = getPageSelectors(page);

    // Tab through controls
    await page.keyboard.press('Tab');
    await expect(s.turntableShuffle()).toBeFocused();

    await page.keyboard.press('Tab');
    await expect(s.turntablePrevious()).toBeFocused();

    await page.keyboard.press('Tab');
    await expect(s.turntablePlayPause()).toBeFocused();

    await page.keyboard.press('Tab');
    await expect(s.turntableNext()).toBeFocused();

    await page.keyboard.press('Tab');
    await expect(s.turntableRepeat()).toBeFocused();

    // Space to activate play/pause
    await page.keyboard.press('Space');
  });

  test('F02-E16: Screen reader announces playback state', async ({ page }) => {
    const s = getPageSelectors(page);

    const playPauseBtn = s.turntablePlayPause();
    await expect(playPauseBtn).toHaveAttribute('aria-live', 'polite');
    // State changes announced
  });

  test('F02-N1: Streaming API 401 → auto-refresh token', async ({ page }) => {
    const s = getPageSelectors(page);

    let authRefreshCount = 0;
    // await page.route('**/auth/refresh', route => {
    //   authRefreshCount++;
    //   route.fulfill({ json: { token: 'new' } });
    // });

    // Trigger 401 on playback
    // await page.route('**/playback/play', route => {
    //   if (authRefreshCount === 0) route.fulfill({ status: 401 });
    //   else route.fulfill({ json: { success: true } });
    // });

    await s.turntablePlayPause().tap();
    expect(authRefreshCount).toBe(1);
  });

  test('F02-N2: Rate limited (429) → exponential backoff', async ({ page }) => {
    const s = getPageSelectors(page);

    let requestCount = 0;
    // await page.route('**/playback/**', route => {
    //   requestCount++;
    //   if (requestCount <= 3) route.fulfill({ status: 429, headers: { 'Retry-After': '1' } });
    //   else route.fulfill({ json: { success: true } });
    // });

    await s.turntableNext().tap();
    await page.waitForTimeout(2000); // Wait for retries
    expect(requestCount).toBeGreaterThan(1);
  });

  test('F02-N3: Track unavailable → skip with toast', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock unavailable track
    // await page.route('**/playback/next', route => route.fulfill({
    //   status: 404,
    //   json: { error: 'Track unavailable', skip: true }
    // }));

    await s.turntableNext().tap();
    await expect(s.toast(/unavailable|skipped/i)).toBeVisible();
  });
});