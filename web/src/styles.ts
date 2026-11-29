/*
 * ページに差し込む CSS: フィルターリストの要素非表示と、PiP 中は動画（とコメント）だけを見せる表示。
 */
import { currentVideo } from './page.ts';
import { currentSite } from './site.ts';

const PIP_CSS = [
  'html.komado-pip, html.komado-pip body { background: #000 !important; overflow: hidden !important; }',
  // 弾幕（livechat/danmaku.ts の .komado-dm）とニコニコのコメント（.komado-pip-overlay）だけは動画の上に残す
  // :where() は詳細度 0 なので、video を表示するルールとの優先順位を変えずに弾幕だけ除外できる
  'html.komado-pip body *:where(:not(.komado-dm, .komado-dm *, .komado-pip-overlay)) { visibility: hidden !important; transform: none !important; contain: none !important; filter: none !important; }',
  'html.komado-pip video { visibility: visible !important; position: fixed !important; top: 0 !important; left: 0 !important;' +
    ' width: 100vw !important; height: 100vh !important; max-width: none !important; max-height: none !important;' +
    ' margin: 0 !important; object-fit: contain !important; background: #000 !important; z-index: 2147483647 !important; }',
  // ニコニコはプレイヤーを特定するセレクタが無いので、PiP に入るときに選んだ <video>（.komado-pip-video）以外は隠す
  'html.komado-pip.komado-pip-marked video:not(.komado-pip-video) { visibility: hidden !important; }',
  // コメントの canvas も動画と同じく画面いっぱいに広げる（object-fit で canvas の縦横比を保つ）
  'html.komado-pip .komado-pip-overlay { visibility: visible !important; position: fixed !important; top: 0 !important; left: 0 !important;' +
    ' width: 100vw !important; height: 100vh !important; max-width: none !important; max-height: none !important;' +
    ' margin: 0 !important; object-fit: contain !important; pointer-events: none !important; z-index: 2147483647 !important; }',
].join('\n');

const PIP_OVERLAY_CLASS = 'komado-pip-overlay';
const PIP_VIDEO_CLASS = 'komado-pip-video';
const PIP_MARKS = [PIP_OVERLAY_CLASS, PIP_VIDEO_CLASS];
/** <html> に付ける「PiP で見せる要素に印を付けた」目印（印が無いときは従来どおり全 video を見せる） */
const PIP_MARKED_CLASS = 'komado-pip-marked';
/** <video> から何階層上までをプレイヤーとみなしてコメントの canvas を探すか */
const OVERLAY_SEARCH_DEPTH = 4;

let selectors: string[] = [];

/** id 付きの <style> を作るか中身を差し替える。document-start 直後で <html> が無ければ何もしない */
export function setStyle(id: string, css: string): void {
  const root = document.head || document.documentElement;
  if (!root) return;
  let el = document.getElementById(id);
  if (!el) {
    el = document.createElement('style');
    el.id = id;
    root.appendChild(el);
  }
  if (el.textContent !== css) el.textContent = css;
}

function applyStyles(): void {
  // 1 セレクタ 1 ルールにして、解釈できないセレクタがあっても他が効くようにする
  setStyle('komado-cosmetic', selectors.map((s) => s + ' { display: none !important; }').join('\n'));
  setStyle('komado-pip', PIP_CSS);
}

export function installStyles(initialSelectors: string[]): void {
  selectors = initialSelectors;
  if (document.documentElement) applyStyles();
  document.addEventListener('DOMContentLoaded', applyStyles);
}

/** フィルター更新時にアプリから呼ばれる */
export function setSelectors(list: string[] | null | undefined): void {
  selectors = list || [];
  applyStyles();
}

export function setPip(on: boolean): void {
  const root = document.documentElement;
  for (const cls of PIP_MARKS) {
    for (const el of Array.from(document.querySelectorAll('.' + cls))) el.classList.remove(cls);
  }
  root.classList.remove(PIP_MARKED_CLASS);
  // 印付けは PiP 用の CSS が効く前（元のレイアウトで大きさを比べられるうち）に行う
  if (on && currentSite() === 'niconico') {
    const video = currentVideo();
    if (video) {
      video.classList.add(PIP_VIDEO_CLASS);
      markCommentOverlays(video);
      root.classList.add(PIP_MARKED_CLASS);
    }
  }
  root.classList.toggle('komado-pip', !!on);
}

/**
 * ニコニコのコメントはプレイヤー内の <canvas> に描かれる。クラス名は難読化されていて変わりやすいので、
 * <video> の近くの祖先から、動画の半分以上の幅がある canvas を探して PiP 中も表示する印を付ける。
 */
function markCommentOverlays(video: HTMLVideoElement): void {
  let node: Element | null = video.parentElement;
  for (let depth = 0; node && depth < OVERLAY_SEARCH_DEPTH; depth++, node = node.parentElement) {
    const canvases = Array.from(node.querySelectorAll('canvas'))
      .filter((c) => c.clientWidth >= video.clientWidth * 0.5);
    if (canvases.length) {
      for (const c of canvases) c.classList.add(PIP_OVERLAY_CLASS);
      return;
    }
  }
}
