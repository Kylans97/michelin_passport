// Rows drawn by script for the Together pages. Text only ever goes in as
// text; links only to the site's own pages.
import { el } from './catalogue';
import { formatDateRange } from '../event-dates';
import { avatar } from './people';
import { memberName, type Member } from './social';
import { shortDate, type Activity, type ActivityFeed } from './together';

const link = (text: string, href: string | null) => {
  if (!href) { const b = el('b'); b.textContent = text; return b; }
  const a = el('a', undefined, text);
  a.href = href;
  return a;
};

/** "and B", "A and B", "A, B and C". */
const names = (xs: string[]) => (xs.length <= 1 ? xs.join('') : `${xs.slice(0, -1).join(', ')} and ${xs[xs.length - 1]}`);

/** One friend's activity, as friend_activity_row.dart: who, what, where,
 *  and a quiet line with the score and the date. */
export function activityRow(item: Activity, feed: ActivityFeed, me: string): HTMLLIElement {
  const li = el('li');
  const friend: Member = feed.friends.get(item.userId) ?? { id: item.userId, username: null, displayName: null, avatarUrl: null };
  li.append(avatar(friend, 44));
  const text = el('div', 'tg-feed-text');
  const line = el('p', 'tg-feed-line');
  const who = link(memberName(friend), `/account/friend?id=${friend.id}`);
  const meta: string[] = [];
  if (item.kind === 'visit') {
    const hotel = item.place.type === 'hotel';
    const others = item.with.filter((id) => id !== item.userId);
    const label = (id: string) => (id === me ? 'you' : feed.friends.get(id) ? memberName(feed.friends.get(id)!) : null);
    const known = others.map(label).filter((x): x is string => !!x);
    if (!known.length) {
      line.append(who, ` ${hotel ? 'stayed at' : 'visited'} `);
    } else if (known.length === 1 && known[0] !== 'you') {
      line.append(who, ` and ${known[0]} ${hotel ? 'stayed together at' : 'dined together at'} `);
    } else {
      line.append(who, ` ${hotel ? 'stayed with' : 'dined with'} ${names(known)} at `);
    }
    line.append(link(item.place.name, item.place.href));
    if (item.rating !== null) meta.push(`${Number(item.rating.toFixed(1))}/10`);
    meta.push(shortDate(item.at));
    const sub = el('p', 'tg-feed-meta');
    if (item.place.award) sub.append(el('span', 'gold', item.place.award), ' ');
    sub.append([item.place.place, ...meta].filter(Boolean).join(' · '));
    text.append(line, sub);
  } else {
    const e = feed.events.get(item.eventId)!;
    const verb = item.kind === 'stamp' ? 'collected a Passport stamp at' : item.status === 'going' ? 'is going to' : 'is interested in';
    line.append(who, ` ${verb} `, link(e.name, e.slug ? `/events/${e.slug}` : null));
    if (item.kind === 'stamp' && item.rating !== null) meta.push(`${Number(item.rating.toFixed(1))}/10`);
    meta.push(formatDateRange({ startDate: e.start, endDate: e.end }));
    text.append(line, el('p', 'tg-feed-meta', meta.join(' · ')));
  }
  li.append(text);
  return li;
}
