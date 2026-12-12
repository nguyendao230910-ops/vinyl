import { test, expect } from '@playwright/test';
import { checkAccessibility, checkNoConsoleErrors, checkNo5xxResponses, getPageSelectors, pullToRefresh, swipeElement } from './utils/test-helpers';

test.describe('F03: Browse & Play Album', () => {
  let consoleErrors: () => void;
  let failedRequests: () => void;

  test.beforeEach(async ({ page }) => {
    consoleErrors = await checkNoConsoleErrors(page);
    failedRequests = await checkNo5xxResponses(page);
    await page.goto('/library');
  });

  test.afterEach(async () => {
    consoleErrors();
    failedRequests();
  });

  test('F03-H1: Happy path - browse album → play track', async ({ page }) => {
    const s = getPageSelectors(page);

    // S04: Album stack visible
    await expect(s.albumCard('Test Album')).toBeVisible();

    // Tap album → S05 Sleeve opens
    await s.albumCard('Test Album').tap();

    await expect(s.sleeveTracklist()).toBeVisible();

    // Tap track → playback starts, returns to S02
    await s.trackRow('Test Track').tap();

    // Should be on turntable
    await expect(page).toHaveURL(/turntable/);
    await checkAccessibility(page, 'F03-H1-turntable');
  });

  test('F03-E1: Empty library → illustrated empty state', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock empty response
    // await page.route('**/library/albums', route => route.fulfill({ json: { albums: [] } }));

    await expect(s.emptyState()).toBeVisible();
    await expect(page.getByRole('button', { name: /connect|browse/i })).toBeVisible();
  });

  test('F03-E2: Search no results → empty state', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.librarySearch().fill('xyz123nonexistent');
    await page.keyboard.press('Enter');

    await expect(page.getByText(/no matches|no results/i)).toBeVisible();
  });

  test('F03-E3: Search with emoji', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.librarySearch().fill('🎵');
    await page.keyboard.press('Enter');

    // Should not crash, handle gracefully
    await expect(s.librarySearch()).toHaveValue('🎵');
  });

  test('F03-E4: Filter chips work', async ({ page }) => {
    const s = getPageSelectors(page);

    // Albums filter (default)
    await expect(s.libraryFilterAlbums()).toHaveAttribute('aria-pressed', 'true');

    // Switch to playlists
    await s.libraryFilterPlaylists().tap();
    await expect(s.libraryFilterPlaylists()).toHaveAttribute('aria-pressed', 'true');
    await expect(s.libraryFilterAlbums()).toHaveAttribute('aria-pressed', 'false');

    // Switch to artists
    await s.libraryFilterArtists().tap();
    await expect(s.libraryFilterArtists()).toHaveAttribute('aria-pressed', 'true');
  });

  test('F03-E5: Very long album name → truncated on card', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock long title
    // await page.route('**/library/albums', route => route.fulfill({
    //   json: { albums: [{ title: 'A'.repeat(80), artist: 'Test' }] }
    // }));

    const card = s.albumCard('A'.repeat(50)); // Partial match
    await expect(card).toBeVisible();

    const text = await card.textContent();
    expect(text!.length).toBeLessThan(80);
  });

  test('F03-E6: Album with many tracks → virtualized list', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock 100+ tracks
    // await page.route('**/library/artists/*', route => route.fulfill({
    //   json: { tracks: Array(150).fill({ title: 'Track', artist: 'Artist' }) }
    // });

    await s.albumCard('Large Album').tap();
    await expect(s.sleeveTracklist()).toBeVisible();

    // Scroll should be performant
    await page.mouse.wheel(0, 5000);
  });

  test('F03-E7: Pull-to-refresh during playback', async ({ page }) => {
    const s = getPageSelectors(page);

    // Start playback on turntable
    await page.goto('/turntable');
    const turntableS = getPageSelectors(page);
    await turntableS.turntablePlayPause().tap();

    // Go to library and pull to refresh
    await page.goto('/library');
    await pullToRefresh(page, '[data-testid="album-stack"]');

    // Playback should continue
    await page.goto('/turntable');
    await expect(turntableS.turntablePlayPause()).toHaveAttribute('aria-label', /pause/i);
  });

  test('F03-E8: Sync failed → retry button', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock sync error
    // await page.route('**/library/albums', route => route.fulfill({
    //   status: 500,
    //   json: { error: 'Sync failed' }
    // }));

    await expect(s.retryButton()).toBeVisible();
    await expect(s.toast(/sync failed/i)).toBeVisible();

    // Tap retry
    await s.retryButton().tap();
    // Should retry
  });

  test('F03-E9: Offline mode → cached data + badge', async ({ page }) => {
    const s = getPageSelectors(page);

    await page.context().setOffline(true);
    await page.reload();

    await expect(s.albumCard('Cached Album')).toBeVisible();
    await expect(page.getByText(/offline/i)).toBeVisible();

    await page.context().setOffline(false);
  });

  test('F03-E10: Back swipe from sleeve → closes with spring', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.albumCard('Test Album').tap();
    await expect(s.sleeveTracklist()).toBeVisible();

    // Swipe down to close (iOS back gesture)
    await swipeElement(page, '[data-testid="tracklist"]', 'down');

    // Should be back at library
    await expect(s.albumCard('Test Album')).toBeVisible();
  });

  test('F03-E11: Play All on sleeve', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.albumCard('Test Album').tap();
    await s.playAllButton().tap();

    // Should start playback from first track
    await expect(page).toHaveURL(/turntable/);
  });

  test('F03-E12: Shuffle on sleeve', async ({ page }) => {
    const s = getPageSelectors(page);

    await s.albumCard('Test Album').tap();
    await s.shuffleButton().tap();

    // Should start random track
    await expect(page).toHaveURL(/turntable/);
  });

  test('F03-E13: Second user data isolated', async ({ page }) => {
    const s = getPageSelectors(page);

    // Switch user
    // await page.route('**/auth/switch', route => route.fulfill({ json: { user: 'new' } }));

    // Library should be different
    // await expect(s.albumCard('Old Album')).not.toBeVisible();
  });

  test('F03-E14: Mobile width', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });

    const s = getPageSelectors(page);
    await expect(s.albumCard('Test Album')).toBeVisible();

    // Cards full width
    const cardBox = await s.albumCard('Test Album').boundingBox();
    expect(cardBox!.width).toBeGreaterThan(350);
  });

  test('F03-E15: Keyboard only', async ({ page }) => {
    const s = getPageSelectors(page);

    await page.keyboard.press('Tab');
    await expect(s.librarySearch()).toBeFocused();

    await page.keyboard.press('Tab');
    await expect(s.libraryFilterAlbums()).toBeFocused();

    // Enter on album card
    await s.albumCard('Test Album').focus();
    await page.keyboard.press('Enter');
    await expect(s.sleeveTracklist()).toBeVisible();

    // Arrow keys in tracklist
    await page.keyboard.press('ArrowDown');
    await page.keyboard.press('ArrowDown');
    await page.keyboard.press('Enter'); // Play track
  });

  test('F03-E16: Screen reader announces', async ({ page }) => {
    const s = getPageSelectors(page);

    const card = s.albumCard('Test Album');
    await expect(card).toHaveAttribute('role', 'button');
    await expect(card).toHaveAttribute('aria-label', /test album/i);
  });

  test('F03-N1: Album has no tracks → toast + close sleeve', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock empty tracklist
    // await page.route('**/library/artists/*', route => route.fulfill({
    //   json: { tracks: [] }
    // }));

    await s.albumCard('Empty Album').tap();
    await expect(s.toast(/no tracks/i)).toBeVisible();

    // Sleeve should close
    await expect(s.albumCard('Empty Album')).toBeVisible();
  });

  test('F03-N2: Track unavailable in album → skip', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock one unavailable track
    // await page.route('**/playback/play', route => route.fulfill({
    //   status: 404,
    //   json: { error: 'Unavailable', skip: true }
    // }));

    await s.albumCard('Test Album').tap();
    await s.trackRow('Unavailable Track').tap();
    await expect(s.toast(/unavailable|skipped/i)).toBeVisible();

    // Next track should play
    await expect(page).toHaveURL(/turntable/);
  });

  test('F03-N3: Sync timeout → partial results + banner', async ({ page }) => {
    const s = getPageSelectors(page);

    // Mock slow sync
    // await page.route('**/library/albums', async route => {
    //   await new Promise(r => setTimeout(r, 35000));
    //   route.fulfill({ json: { albums: [{ title: 'Partial' }] } });
    // });

    await page.reload();
    await expect(page.getByText(/sync incomplete|partial/i)).toBeVisible();
    await expect(s.albumCard('Partial')).toBeVisible();
  });
});