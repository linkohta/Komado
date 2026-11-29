/*
 * YouTube の再生終了後に次の動画へ進める（自動再生の補助）。
 *
 * YouTube（モバイル版）は自動再生の ON でも、WebView・バックグラウンド・PiP 中などでは終了画面のまま止まることがある。
 * 動画が終わってから少し待ち、YouTube 自身が次へ進まなかったときだけ、こちらで次の動画を開く。
 * プレイヤーの自動再生スイッチが OFF のとき・ループ再生・ショート・ライブでは何もしない。
 */
import { currentVideo, currentVideoId } from './page.ts';
import { mediaSessionHandler } from './playback.ts';

// ------------------------------------------------------------------ YouTube に依存する値

/** YouTube 自身の自動再生（カウントダウン）に任せて待つ時間 */
export const GRACE_MS = 5000;

/** プレイヤーの自動再生スイッチ。aria-pressed / aria-checked が "false" なら OFF */
const AUTOPLAY_TOGGLES = [
  '.ytm-autonav-toggle-button-container [aria-pressed]',
  '.ytm-autonav-toggle-button-container[aria-pressed]',
  '.ytp-autonav-toggle-button[aria-checked]',
].join(', ');

/** 広告の再生中（広告の終了で 'ended' が来ても次へ進めない） */
const AD_SHOWING = '.html5-video-player.ad-showing, .html5-video-player.ad-interrupting';

/** 終了画面の「次の動画を再生」ボタン */
const UP_NEXT_BUTTONS = '.ytp-autonav-endscreen-upnext-play-button, .ytm-autonav-endscreen-upnext-play-button';

/** 再生ページの関連動画（先頭が「次の動画」）。広告枠の中のリンクは含めない */
const RELATED_LINKS = [
  'ytm-item-section-renderer[section-identifier="related-items"] a[href^="/watch"]',
  'ytm-single-column-watch-next-results-renderer a[href^="/watch"]',
  'ytm-watch-next-secondary-results-renderer a[href^="/watch"]',
].join(', ');

// ------------------------------------------------------------------ 判定（純粋関数。テスト対象）

export interface PendingNext {
  videoId: string;
  endedAt: number;
}

export interface AdvanceInput {
  pending: PendingNext | null;
  currentId: string | null;
  now: number;
  /** 今の <video> が終了したままか（巻き戻して再生し直したら false） */
  stillEnded: boolean;
  autoplayOff: boolean;
}

/** 'wait': まだ待つ, 'cancel': 進めない（YouTube が進めた・ユーザーが操作した等）, 'advance': 次へ進める */
export function decide(input: AdvanceInput): 'wait' | 'cancel' | 'advance' {
  const { pending } = input;
  if (!pending) return 'cancel';
  if (input.currentId !== pending.videoId || !input.stillEnded || input.autoplayOff) return 'cancel';
  return input.now - pending.endedAt >= GRACE_MS ? 'advance' : 'wait';
}

/** 自動で次へ進めてよい動画か（/watch のみ。ショートはループ前提、ライブは長さが無い） */
export function isAdvanceable(pathname: string, video: { loop: boolean; duration: number }): boolean {
  return pathname === '/watch' && !video.loop && isFinite(video.duration) && video.duration > 0;
}

// ------------------------------------------------------------------ DOM

let pending: PendingNext | null = null;
let timer: ReturnType<typeof setTimeout> | undefined;

function isAutoplayOff(): boolean {
  const toggle = document.querySelector(AUTOPLAY_TOGGLES);
  if (!toggle) return false; // スイッチが見つからなければ YouTube の既定（ON）とみなす
  const state = toggle.getAttribute('aria-pressed') ?? toggle.getAttribute('aria-checked');
  return state === 'false';
}

/** メインプレイヤーの 'ended' で呼ぶ */
export function onVideoEnded(video: HTMLVideoElement): void {
  const id = currentVideoId();
  if (!id || !isAdvanceable(location.pathname, video) || document.querySelector(AD_SHOWING)) return;
  pending = { videoId: id, endedAt: Date.now() };
  clearTimeout(timer);
  timer = setTimeout(checkAutoNext, GRACE_MS + 100);
}

/** 'ended' 後のタイマーと、main.ts の 1 秒ごとの見回りから呼ぶ（タイマーが間引かれても進められるように） */
export function checkAutoNext(): void {
  if (!pending) return;
  const video = currentVideo();
  const result = decide({
    pending,
    currentId: currentVideoId(),
    now: Date.now(),
    stillEnded: !!video && video.ended,
    autoplayOff: isAutoplayOff(),
  });
  if (result === 'wait') return;
  pending = null;
  clearTimeout(timer);
  if (result === 'advance') playNext();
}

/** プレイリストなら YouTube の「次へ」、それ以外は終了画面のボタンか関連動画の先頭を開く */
function playNext(): void {
  const next = mediaSessionHandler('nexttrack');
  if (next) {
    next({ action: 'nexttrack' });
    return;
  }
  const upNext = document.querySelector<HTMLElement>(UP_NEXT_BUTTONS);
  if (upNext) {
    upNext.click();
    return;
  }
  // リンクのクリックなら YouTube の SPA 遷移になる（ページの再読み込みより速く、履歴にも残る）
  const link = document.querySelector<HTMLAnchorElement>(RELATED_LINKS);
  if (link) link.click();
}
