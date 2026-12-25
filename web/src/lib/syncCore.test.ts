import test from 'node:test'; import assert from 'node:assert/strict'; import { clean, diff, merge } from './syncCore';
const base = () => ({ workouts: {}, routines: {}, folders: {}, measures: {}, custom: {} }) as any;
test('private workouts and photos stay on the phone', () => {
  const s = base(); s.workouts = { a: { id: 'a', media: [{ uri: 'x' }] }, b: { id: 'b', private: true } }; s.measures = { m: { id: 'm', v: {}, photo: 'p' } };
  const d = diff(s, {}); assert.equal(d.up.length, 2); assert(!JSON.stringify(d.up).includes('uri')); assert(!('photo' in clean('measures', s.measures.m)!));
  assert.deepEqual(diff({ ...s, workouts: { a: { ...s.workouts.a, private: true } } }, d.now).del, [{ c: 'workouts', i: 'a' }]);
});
test('unchanged records are not sent again, whatever the key order', () => { const s = base(); s.routines = { r: { id: 'r', title: 't', idx: 1 } }; const { now } = diff(s, {}); s.routines = { r: { idx: 1, title: 't', id: 'r', notes: undefined } }; assert.equal(diff(s, now).up.length, 0); });
test('server changes apply, local edits win, media survives', () => {
  const s = base(); s.routines = { r: { id: 'r', title: 'old' }, e: { id: 'e', title: 'mine' } }; s.workouts = { w: { id: 'w', title: 'a', media: [1] } }; const { now } = diff(s, {}); s.routines.e = { id: 'e', title: 'edited here' };
  const x = merge(s, now, [{ c: 'routines', i: 'r', d: { title: 'new' } }, { c: 'routines', i: 'e', d: { title: 'theirs' } }, { c: 'routines', i: 'n', d: { title: 'added' } }, { c: 'workouts', i: 'w', d: { title: 'b' } }]) as any;
  assert.equal(x.next.routines.r.title, 'new'); assert.equal(x.next.routines.e.title, 'edited here'); assert.equal(x.next.routines.n.title, 'added'); assert.deepEqual(x.next.workouts.w, { title: 'b', id: 'w', media: [1] }); assert.equal(diff(x.next, x.sent).up.length, 1);
  assert(!('r' in (merge(x.next, x.sent, [{ c: 'routines', i: 'r', d: null }]) as any).next.routines));
});
test('a record deleted here is not brought back before the deletion is sent', () => { const s = base(); s.routines = { r: { id: 'r' } }; const { now } = diff(s, {}); s.routines = {}; assert.equal(merge(s, now, [{ c: 'routines', i: 'r', d: { id: 'r' } }]).n, 0); });
