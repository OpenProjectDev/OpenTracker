"""Two demo backups for the store screenshots, English (Gregorian) and Persian
(Jalali). All invented, and made to look good: trackers like the templates, goals
that are partly met, mood and workouts that follow sleep, so Statistics has
something to show, and a Journal page for today.

    python tool/make_store_demo_backup.py [--today 2026-12-01] [--out DIR]

Take the screenshots on --today. Deterministic. Output: build/store_demo/.
Restoring replaces data: only on the emulator, never on a real phone.
"""

import argparse
import json
import os
import random
import uuid
from datetime import datetime, timedelta, timezone

TEHRAN = timezone(timedelta(hours=3, minutes=30))
DAYS = 90

WORDS = {
    'en': {
        'sleep': 'Sleep', 'quality': 'Quality', 'water': 'Water', 'amount': 'Amount', 'workout': 'Workout',
        'length': 'Length', 'type': 'Type', 'types': ['Run', 'Strength', 'Yoga', 'Walk'], 'mood': 'Mood',
        'level': 'Level', 'levels': ['Very low', 'Low', 'Okay', 'Good', 'Great'], 'teeth': 'Teeth care',
        'weight': 'Weight', 'reading': 'Reading', 'pages': 'Pages', 'plants': 'Plants',
        'entry_notes': ['Easy pace along the river', 'New personal best'],
        'today': ['# Today', '☑ Morning walk', '☐ Call the dentist', '☐ Buy coffee beans', '',
                  '# Ideas', '• A weekend hike', '• Try the new recipe', '', '[08:30] Slept well, clear head'],
        'older': ['A quiet day. Read for an hour before bed', '# Week review\nMore water, less coffee',
                  '1. Pack the bag\n2. Charge the camera\n3. Leave by eight'],
    },
    'fa': {
        'sleep': 'خواب', 'quality': 'کیفیت', 'water': 'آب', 'amount': 'مقدار', 'workout': 'ورزش',
        'length': 'مدت', 'type': 'نوع', 'types': ['دویدن', 'قدرتی', 'یوگا', 'پیاده‌روی'], 'mood': 'حال‌وهوا',
        'level': 'سطح', 'levels': ['خیلی پایین', 'پایین', 'معمولی', 'خوب', 'عالی'], 'teeth': 'مسواک',
        'weight': 'وزن', 'reading': 'مطالعه', 'pages': 'صفحه', 'plants': 'گلدان‌ها',
        'entry_notes': ['دویدن آرام کنار رودخانه', 'رکورد تازه'],
        'today': ['# امروز', '☑ پیاده‌روی صبح', '☐ تماس با دندان‌پزشک', '☐ خرید قهوه', '',
                  '# ایده‌ها', '• کوه آخر هفته', '• امتحان دستور تازه', '', '[08:30] خوب خوابیدم، سرحالم'],
        'older': ['روز آرامی بود. پیش از خواب یک ساعت خواندم', '# مرور هفته\nآب بیشتر، قهوهٔ کمتر',
                  '1. بستن کوله\n2. شارژ دوربین\n3. حرکت ساعت هشت'],
    },
}


def build(lang, today):
    w = WORDS[lang]
    rand = random.Random(20261201)
    midnight = datetime(today.year, today.month, today.day, tzinfo=TEHRAN)
    now = midnight + timedelta(hours=21, minutes=30)

    def ms(dt):
        return int(dt.timestamp() * 1000)

    def uid():
        return str(uuid.UUID(int=rand.getrandbits(128), version=4))

    def clamp(x, lo, hi):
        return max(lo, min(hi, x))

    def gauss(mu, sd, lo, hi):
        return clamp(rand.gauss(mu, sd), lo, hi)

    trackers, entries, journal = [], [], []

    def mod(name, kind, **kw):
        m = {'id': uid(), 'name': name, 'type': kind, 'noteEnabled': False, 'description': '',
             'goalMin': None, 'goalMax': None, 'goalBasis': 'perEntry', 'target': None, 'decimals': 0,
             'unit': '', 'choices': [], 'multiSelect': False, 'aggregation': 'sum', 'wholeOnEndDay': False,
             'goalUnit': None}
        m.update(kw)
        return m

    def tracker(name, icon, color, modules, with_time=True, per=None):
        t = {'id': uid(), 'name': name, 'color_value': color, 'icon': icon, 'with_time': int(with_time),
             'note_enabled': 0, 'created_at': ms(midnight - timedelta(days=DAYS + 1)),
             'modules_json': json.dumps(modules, ensure_ascii=False),
             'schedule_json': json.dumps({'unit': per, 'length': 1, 'basis': 'calendar', 'onePerSpan': False})
             if per else None,
             'last_modified': ms(now), 'pinned': 0, 'sort_order': 1000 * (len(trackers) + 1), 'description': None}
        trackers.append(t)
        return t

    def add(t, start, values=None, end=None, note=None):
        if start > now:
            return
        end = min(end, now) if end else None
        when = min(end or start, now)
        entries.append({'id': uid(), 'tracker_id': t['id'], 'start': ms(start),
                        'ended_at': ms(end) if end else None, 'running': 0,
                        'values_json': json.dumps(values or {}, ensure_ascii=False, separators=(',', ':')),
                        'note': note, 'last_modified': ms(when), 'created_at': ms(when),
                        'paused_at': None, 'paused_ms': 0})

    s_len = mod('', 'duration', primary=True, wholeOnEndDay=True, goalUnit='hoursMinutes', goalMin=7, goalMax=9)
    s_q = mod(w['quality'], 'number', aggregation='average')
    sleep = tracker(w['sleep'], 'moon', 0xFF5C6BC0, [s_len, s_q], with_time=False)

    water_m = mod(w['amount'], 'number', unit='ml', primary=True, goalMin=2000, goalBasis='perSpan')
    water = tracker(w['water'], 'glass-water-droplet', 0xFF29B6F6, [water_m], per='day')

    wo_len = mod(w['length'], 'duration', goalUnit='minutes')
    wo_type = mod(w['type'], 'choice', primary=True, goalMin=3, goalBasis='perSpan',
                  choices=[{'label': x, 'weight': None} for x in w['types']])
    workout = tracker(w['workout'], 'dumbbell-fitness', 0xFFFFA726, [wo_type, wo_len], per='week')

    mood_m = mod(w['level'], 'choice', primary=True, aggregation='average',
                 choices=[{'label': x, 'weight': float(i + 1)} for i, x in enumerate(w['levels'])])
    mood = tracker(w['mood'], 'face-smile-halo', 0xFFAB47BC, [mood_m])

    teeth_m = mod('', 'flag', primary=True, goalMin=2, goalBasis='perSpan')
    teeth = tracker(w['teeth'], 'tooth', 0xFF26C6DA, [teeth_m], per='day')

    weight_m = mod(w['weight'], 'number', unit='kg', decimals=1, primary=True, aggregation='latest', goalMax=72)
    weight = tracker(w['weight'], 'scale', 0xFF78909C, [weight_m])

    read_len = mod('', 'duration', primary=True, goalUnit='hoursMinutes', goalMin=3, goalBasis='perSpan')
    read_pages = mod(w['pages'], 'number')
    reading = tracker(w['reading'], 'book-open-cover', 0xFF66BB6A, [read_len, read_pages], per='week')

    kg = 76.4
    for back in range(DAYS, -1, -1):
        d = midnight - timedelta(days=back)
        weekend = d.weekday() in ((3, 4) if lang == 'fa' else (5, 6))
        slept = gauss(7.1 + (0.8 if weekend else 0), 0.9, 4.8, 9.6)
        bed = d - timedelta(minutes=int(gauss(35, 35, -60, 100)))
        add(sleep, bed, {s_q['id']: float(int(clamp(gauss(8 * slept + 18, 6, 30, 98), 30, 98)))},
            bed + timedelta(minutes=int(slept * 60)))

        total = gauss(1700 + 7 * (DAYS - back), 380, 800, 3000)
        at = 8.2
        while total > 150 and at < 21.2:
            drink = min(total, rand.choice([200, 250, 300, 400]))
            add(water, d + timedelta(hours=at), {water_m['id']: float(int(drink // 10 * 10))})
            total -= drink
            at += gauss(1.8, 0.5, 0.9, 2.8)

        trained = rand.random() < clamp(0.18 + 0.16 * (slept - 6), 0.1, 0.75)
        if trained:
            kind = rand.choice(w['types'])
            start = d + timedelta(hours=gauss(18, 1, 7, 20))
            mins = int(gauss(42, 12, 20, 75))
            add(workout, start, {wo_type['id']: [kind], wo_len['id']: mins},
                note=rand.choice(w['entry_notes']) if rand.random() < 0.12 else None)

        score = 3.1 + 0.55 * (slept - 7.1) + (0.7 if trained else -0.1)
        level = int(clamp(round(rand.gauss(score, 0.55)), 1, 5))
        add(mood, d + timedelta(hours=gauss(20.6, 0.4, 19.5, 21.4)), {mood_m['id']: [w['levels'][level - 1]]})

        add(teeth, d + timedelta(hours=gauss(7.6, 0.3, 6.8, 8.2)))
        if rand.random() < 0.84:
            add(teeth, d + timedelta(hours=gauss(21.0, 0.2, 20.5, 21.4)))

        if d.weekday() in (0, 3):
            kg += gauss(-0.17, 0.18, -0.5, 0.25)
            add(weight, d + timedelta(hours=7.2), {weight_m['id']: round(kg, 1)})

        if rand.random() < 0.55:
            mins = int(gauss(38, 14, 15, 80))
            start = d + timedelta(hours=gauss(19.4, 0.5, 18.5, 20.2))
            add(reading, start, {read_pages['id']: float(int(mins * 0.7))}, start + timedelta(minutes=mins))

    def note(at, text):
        journal.append({'id': uid(), 'at': ms(at), 'text': text, 'tracker_ids': '[]', 'attachments': '[]',
                        'created_at': ms(at), 'last_modified': ms(at)})

    note(midnight + timedelta(hours=9), '\n'.join(w['today']))
    for back in range(1, DAYS, 2):
        note(midnight - timedelta(days=back) + timedelta(hours=21.8), w['older'][back % len(w['older'])])

    entries.sort(key=lambda e: e['start'])
    journal.sort(key=lambda n: n['at'])
    prefs = {'settings.locale': lang, 'settings.calendar': 'jalali' if lang == 'fa' else 'gregorian',
             'onboarding_done_v1': True}
    return {'app': 'OpenTracker', 'format': 7,
            'tables': {'trackers': trackers, 'entries': entries, 'journal': journal},
            'prefs': prefs, 'files': {}}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--today', default=datetime.now(TEHRAN).strftime('%Y-%m-%d'))
    ap.add_argument('--out', default=os.path.join('build', 'store_demo'))
    a = ap.parse_args()
    today = datetime.strptime(a.today, '%Y-%m-%d')
    os.makedirs(a.out, exist_ok=True)
    for lang in ('en', 'fa'):
        data = build(lang, today)
        path = os.path.join(a.out, f'OpenTracker-demo-{lang}.json')
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(data, f, ensure_ascii=False, separators=(',', ':'))
        t = data['tables']
        print(path, len(t['trackers']), 'trackers,', len(t['entries']), 'entries,', len(t['journal']), 'notes')


if __name__ == '__main__':
    main()
