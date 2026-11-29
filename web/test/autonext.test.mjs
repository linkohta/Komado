// 再生終了後に次の動画へ進めるかどうかの判定のテスト
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { decide, GRACE_MS, isAdvanceable } from '../src/autonext.ts';

const pending = { videoId: 'aaaaaaaaaaa', endedAt: 1000 };
const base = { pending, currentId: 'aaaaaaaaaaa', now: 1000, stillEnded: true, autoplayOff: false };

test('終了直後は YouTube 自身の自動再生を待ち、待ち時間を過ぎたら進める', () => {
  assert.equal(decide({ ...base, now: 1000 + GRACE_MS - 1 }), 'wait');
  assert.equal(decide({ ...base, now: 1000 + GRACE_MS }), 'advance');
});

test('YouTube が先に次へ進んだ・巻き戻して再生した・自動再生 OFF なら進めない', () => {
  const late = 1000 + GRACE_MS;
  assert.equal(decide({ ...base, now: late, currentId: 'bbbbbbbbbbb' }), 'cancel');
  assert.equal(decide({ ...base, now: late, currentId: null }), 'cancel');
  assert.equal(decide({ ...base, now: late, stillEnded: false }), 'cancel');
  assert.equal(decide({ ...base, now: late, autoplayOff: true }), 'cancel');
  assert.equal(decide({ ...base, now: late, pending: null }), 'cancel');
});

test('通常の動画ページだけを対象にする（ループ・ショート・ライブは除く）', () => {
  assert.equal(isAdvanceable('/watch', { loop: false, duration: 300 }), true);
  assert.equal(isAdvanceable('/watch', { loop: true, duration: 300 }), false);
  assert.equal(isAdvanceable('/shorts/aaaaaaaaaaa', { loop: false, duration: 30 }), false);
  assert.equal(isAdvanceable('/watch', { loop: false, duration: Infinity }), false);
  assert.equal(isAdvanceable('/watch', { loop: false, duration: NaN }), false);
});
