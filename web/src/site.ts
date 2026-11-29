/*
 * 今どのサイトに注入されているか。スクリプト本体は全サイト共通で、サイト固有の処理はここで分岐する。
 * 値はアプリ側（Site.kt の id）と揃える。
 */

export type Site = 'youtube' | 'niconico';

/** ホスト名からサイトを決める。どちらでもなければ null（アプリは対応サイトにしか注入しないので通常は来ない） */
export function siteOf(hostname: string): Site | null {
  const host = hostname.toLowerCase();
  const owns = (domain: string) => host === domain || host.endsWith('.' + domain);
  if (owns('youtube.com')) return 'youtube';
  if (owns('nicovideo.jp')) return 'niconico';
  return null;
}

export function currentSite(): Site | null {
  return siteOf(location.hostname);
}
