// URL からの動画 ID・サイト判定・タイトル整形のテスト
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { cleanTitle, videoIdFromUrl } from '../src/page.ts';
import { siteOf } from '../src/site.ts';

test('ホスト名からサイトを判定する（サブドメインを含み、似た名前は含まない）', () => {
  assert.equal(siteOf('m.youtube.com'), 'youtube');
  assert.equal(siteOf('sp.nicovideo.jp'), 'niconico');
  assert.equal(siteOf('live.nicovideo.jp'), 'niconico');
  assert.equal(siteOf('WWW.NICOVIDEO.JP'), 'niconico');
  assert.equal(siteOf('evilnicovideo.jp'), null);
  assert.equal(siteOf('accounts.google.com'), null);
});

test('YouTube の動画 ID を /watch・/shorts・/live から取り出す', () => {
  assert.equal(videoIdFromUrl('youtube', 'https://m.youtube.com/watch?v=dQw4w9WgXcQ&t=10'), 'dQw4w9WgXcQ');
  assert.equal(videoIdFromUrl('youtube', 'https://m.youtube.com/shorts/dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
  assert.equal(videoIdFromUrl('youtube', 'https://m.youtube.com/live/dQw4w9WgXcQ?si=x'), 'dQw4w9WgXcQ');
  assert.equal(videoIdFromUrl('youtube', 'https://m.youtube.com/'), null);
});

test('ニコニコの動画 ID と生放送 ID を /watch/ から取り出す', () => {
  assert.equal(videoIdFromUrl('niconico', 'https://sp.nicovideo.jp/watch/sm9'), 'sm9');
  assert.equal(videoIdFromUrl('niconico', 'https://www.nicovideo.jp/watch/so38016254?ref=x'), 'so38016254');
  assert.equal(videoIdFromUrl('niconico', 'https://www.nicovideo.jp/watch/1234567890'), '1234567890');
  assert.equal(videoIdFromUrl('niconico', 'https://live.nicovideo.jp/watch/lv345678901'), 'lv345678901');
  assert.equal(videoIdFromUrl('niconico', 'https://sp.nicovideo.jp/watch/sm9/'), 'sm9');
  assert.equal(videoIdFromUrl('niconico', 'https://sp.nicovideo.jp/ranking'), null);
  assert.equal(videoIdFromUrl('niconico', 'https://sp.nicovideo.jp/watch/'), null);
  assert.equal(videoIdFromUrl('niconico', 'https://sp.nicovideo.jp/watch?v=sm9'), null);
});

test('サイトが不明・URL が壊れているときは null', () => {
  assert.equal(videoIdFromUrl(null, 'https://example.com/watch?v=dQw4w9WgXcQ'), null);
  assert.equal(videoIdFromUrl('youtube', 'not a url'), null);
});

test('タイトル末尾のサイト名を落とす', () => {
  assert.equal(cleanTitle('動画タイトル - YouTube'), '動画タイトル');
  assert.equal(cleanTitle('新・豪血寺一族 -煩悩解放 - レッツゴー！陰陽師 - ニコニコ動画'), '新・豪血寺一族 -煩悩解放 - レッツゴー！陰陽師');
  assert.equal(cleanTitle('番組名 - ニコニコ生放送'), '番組名');
  assert.equal(cleanTitle('ハイフン-を含む-タイトル'), 'ハイフン-を含む-タイトル');
});
