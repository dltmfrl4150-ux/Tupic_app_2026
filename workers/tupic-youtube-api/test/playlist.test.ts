import { describe, expect, it } from 'vitest';
import { isValidPlaylistId } from '../src/youtube/ids';
import { fetchPlaylistVideos } from '../src/youtube/playlist';
import { youtubeGet } from '../src/youtube/client';
import { ApiError } from '../src/errors';

describe('playlist id validation', () => {
  it('rejects bad playlist ids', () => {
    expect(isValidPlaylistId('')).toBe(false);
    expect(isValidPlaylistId('../etc/passwd')).toBe(false);
    expect(isValidPlaylistId('https://evil.example')).toBe(false);
    expect(isValidPlaylistId('PLabcdefghijklmnopqrstuv')).toBe(true);
  });
});

describe('youtube client SSRF guard', () => {
  it('rejects non-allowlisted paths', async () => {
    await expect(
      youtubeGet({
        apiKey: 'test-key',
        path: 'search',
        query: {},
        fetchImpl: async () => new Response('{}'),
      }),
    ).rejects.toBeInstanceOf(ApiError);
  });
});

describe('fetchPlaylistVideos (mocked YouTube)', () => {
  it('parses public playlist into Flutter-compatible schema', async () => {
    let calls = 0;
    const fetchImpl: typeof fetch = async (input) => {
      calls += 1;
      const url = String(input);
      expect(url).toContain('googleapis.com/youtube/v3/');
      expect(url).not.toContain('evil');

      if (url.includes('/playlistItems')) {
        return new Response(
          JSON.stringify({
            items: [
              {
                snippet: {
                  title: 'Hello',
                  position: 0,
                  publishedAt: '2024-01-01T00:00:00Z',
                  thumbnails: {
                    medium: {
                      url: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg',
                    },
                  },
                  resourceId: { videoId: 'dQw4w9WgXcQ' },
                },
                contentDetails: { videoId: 'dQw4w9WgXcQ' },
              },
              {
                snippet: {
                  title: 'Private video',
                  position: 1,
                  resourceId: { videoId: 'aaaaaaaaaaa' },
                },
                contentDetails: { videoId: 'aaaaaaaaaaa' },
              },
            ],
          }),
          { status: 200 },
        );
      }

      if (url.includes('/videos')) {
        return new Response(
          JSON.stringify({
            items: [
              {
                id: 'dQw4w9WgXcQ',
                snippet: {
                  title: 'Hello',
                  channelTitle: 'Channel',
                  thumbnails: {
                    medium: {
                      url: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg',
                    },
                  },
                },
                status: { privacyStatus: 'public', embeddable: true },
                contentDetails: { contentRating: {} },
              },
            ],
          }),
          { status: 200 },
        );
      }

      return new Response('not found', { status: 404 });
    };

    const payload = await fetchPlaylistVideos({
      apiKey: 'test-key-not-real',
      playlistId: 'PLabcdefghijklmnopqrstuv',
      maxVideos: 50,
      fetchImpl,
    });

    expect(calls).toBeGreaterThanOrEqual(2);
    expect(payload.playlistId).toBe('PLabcdefghijklmnopqrstuv');
    expect(payload.videos).toHaveLength(1);
    expect(payload.videos[0].youtubeVideoId).toBe('dQw4w9WgXcQ');
    expect(payload.excludedPrivateDeleted).toBeGreaterThanOrEqual(1);
    expect(payload.fromCache).toBe(false);
    expect(payload).toHaveProperty('hasMore');
    expect(payload).toHaveProperty('truncatedByLimit');
    expect(payload).toHaveProperty('ageRestrictedVideos');
    expect(payload).toHaveProperty('excludedVideoIds');
  });
});
