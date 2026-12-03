import type { FinickyConfig, BrowserResolver, BrowserHandler } from '/Applications/Finicky.app/Contents/Resources/finicky.d.ts';

const yaDomains = [
  'ya.ru',
  'yandex-team.ru',
  'yandex.ru',
  'yandex.zoom.us',
  'yandex.net',
  'yandex.cloud',
  'yandexcloud.net',
];

const workBrowser: BrowserResolver = (url: URL) => ({
  // TODO: replace with profile instead of args once https://github.com/johnste/finicky/pull/493 gets into release
  name: 'Yandex',
  args: [
    // add -n flag for the open command, and others for the browser itself
    // see https://github.com/johnste/finicky/blob/53414af0c1caba2a606e512848486366baa9c366/apps/finicky/src/browser/launcher.go#L73-L97
    '-n',
    '--args',
    '--profile-directory=Default',
    url.href,
  ],
});

const workAppBundleIDs = [
  'ru.keepcoder.Telegram',
  'ru.yandex.desktop.telemost',
];

const regexStrFrom = (strings: string[]) =>
  strings
    // Escape special characters
    .map(s => s.replace(/[()[\]{}*+?^$|#.,\/\\\s-]/g, '\\$&'))
    // Sort for maximal munch
    .sort((a, b) => b.length - a.length)
    .join('|');

const yaDomainRegexp = new RegExp(
  '^(.*\\.|)(' + regexStrFrom(yaDomains) + ')$'
);

let handlers: BrowserHandler[] = [
  // Open Zoom links in Zoom
  {
    match: (url: URL) => url.protocol === 'zoomus',
    browser: 'us.zoom.xos',
  },
  // Open Spotify links in Spotify
  {
    match: finicky.matchHostnames('open.spotify.com'),
    browser: 'Spotify',
  },
  // Open Telemost links in Telemost
  {
    match: (url) => url.protocol === 'telemost:' || (
      url.host === 'telemost.360.yandex.ru' && /\/j\/\d+/.test(url.pathname)
    ),
    browser: 'ru.yandex.desktop.telemost',
  },
];

const isWorkOS = finicky.getSystemInfo().name.split('.')[0].endsWith('-osx');

if (isWorkOS) {
  console.log('Work OS detected');

  // Open Work domains in Yandex
  handlers.push({
    match: (url: URL) => yaDomainRegexp.test(url.host),
    browser: workBrowser,
  });

  // Finally, open all http/https from work apps in Yandex
  handlers.push({
    match: (url: URL, { opener }) => (
      url.protocol === 'https:' || url.protocol === 'http:'
    ) && workAppBundleIDs.includes(opener?.bundleId!),
    browser: workBrowser,
  });
}

const defaultBrowser = 'Firefox';

export default {
  defaultBrowser,
  options: {
    keepRunning: true,
    hideIcon: false,
  },
  rewrite: [
    // HTTPS chat links are treated as calls by the desktop app; use its chat deep link.
    {
      match: (url) => (
        url.protocol === 'https:' || url.protocol === 'http:'
      ) && [
        'telemost.yandex.ru',
        'telemost.360.yandex.ru',
      ].includes(url.host) && url.pathname === '/join' && url.hash !== '',
      url: (url) => `telemost://ychat/${url.host}${url.pathname}${url.search}${url.hash}`,
    },
    // Open Zoom links in Zoom App
    {
      match: (url) => url.host.includes('zoom.us') && /\/j\/\d+/.test(url.pathname),
      url(url: URL) {
        const pwd = url.search.match(/pwd=(\w*)/)?.[1] || '';
        const pwdPart = pwd ? `&pwd=${pwd}` : '';
        const conf = url.pathname.match(/\/j\/(\d+)/)![1];

        return {
          search: `action=join&confno=${conf}${pwdPart}`,
          pathname: '/join',
          protocol: 'zoomus',
        } as URL;
      },
    },
    // Open Spotify links in Spotify -- need to remove search from them
    {
      match: finicky.matchHostnames('open.spotify.com'),
      url(_url: URL) {
        let url = new URL(_url);
        url.search = '';
        return url;
      },
    },
  ],
  handlers,
} satisfies FinickyConfig;
