/*
 * 表示中のページから「今どの動画を見ているか」を読む。サイトごとの違い（セレクタ・URL 形式・タイトル）はここに集める。
 */
import { currentSite, type Site } from './site.ts';

// ------------------------------------------------------------------ YouTube / ニコニコに依存する値

/** YouTube のメインプレイヤーの <video>（おすすめ欄のインライン再生などは含めない） */
const YOUTUBE_PLAYER_VIDEO = '.html5-video-player video';

/** ニコニコの動画 ID（sm9 / so123 / nm123 / 数字だけのスレッド ID）と生放送 ID（lv123）。/watch/<id> に入る */
const NICONICO_WATCH_PATH = /^\/watch\/((?:[a-z]{2})?\d+)(?:[/?#]|$)/;

/** document.title の末尾に付くサイト名 */
const TITLE_SUFFIX = /\s+-\s+(?:YouTube|ニコニコ動画|ニコニコ生放送|niconico)$/;

// ------------------------------------------------------------------ 純粋関数（テスト対象）

/** URL から動画 ID を取り出す。動画ページでなければ null */
export function videoIdFromUrl(site: Site | null, href: string): string | null {
  let url: URL;
  try {
    url = new URL(href);
  } catch {
    return null;
  }
  if (site === 'youtube') {
    // /watch?v= と /shorts/ /live/
    if (url.pathname === '/watch') return url.searchParams.get('v');
    const m = url.pathname.match(/^\/(?:shorts|live)\/([\w-]{11})/);
    return m ? m[1] : null;
  }
  if (site === 'niconico') {
    const m = url.pathname.match(NICONICO_WATCH_PATH);
    return m ? m[1] : null;
  }
  return null;
}

/** 通知に出すタイトル（末尾のサイト名を落とす） */
export function cleanTitle(title: string): string {
  return title.replace(TITLE_SUFFIX, '');
}

// ------------------------------------------------------------------ DOM

/** メインプレイヤーの <video> */
export function currentVideo(): HTMLVideoElement | null {
  if (currentSite() === 'niconico') return largestVideo();
  return document.querySelector<HTMLVideoElement>(YOUTUBE_PLAYER_VIDEO) || document.querySelector('video');
}

/**
 * ニコニコはプレイヤーのクラス名が難読化されていて変わりやすいので、セレクタに頼らず一番大きい <video> を選ぶ。
 * バックグラウンドでもレイアウトは残るので大きさで比べられる。どれも大きさが無ければ最初のもの。
 */
function largestVideo(): HTMLVideoElement | null {
  let best: HTMLVideoElement | null = null;
  let bestArea = -1;
  for (const video of Array.from(document.querySelectorAll('video'))) {
    const area = video.clientWidth * video.clientHeight;
    if (area > bestArea) {
      best = video;
      bestArea = area;
    }
  }
  return best;
}

/** 現在の動画 ID。動画ページでなければ null */
export function currentVideoId(): string | null {
  return videoIdFromUrl(currentSite(), location.href);
}

/**
 * MediaSession にサムネイルが無いときの代わり（ニコニコ用）。og:image を使うが、画面遷移の直後は
 * 前の動画のまま残っていることがあるので、og:url が今の動画を指しているときだけ使う。
 */
export function pageArtwork(videoId: string | null): string | null {
  if (!videoId || currentSite() !== 'niconico') return null;
  const ogUrl = document.querySelector<HTMLMetaElement>('meta[property="og:url"]');
  const ogImage = document.querySelector<HTMLMetaElement>('meta[property="og:image"]');
  if (!ogUrl || !ogImage || videoIdFromUrl('niconico', ogUrl.content) !== videoId) return null;
  return ogImage.content || null;
}

export function isVideo(target: EventTarget | null): target is HTMLVideoElement {
  return !!target && (target as Element).tagName === 'VIDEO';
}
