import { CATALOG } from '../src/lib/catalog'
import { CATALOG_EN, GROUPS_EN } from '../src/lib/catalog.en'
import { writeFileSync } from 'node:fs'

const library = CATALOG.flatMap(group => group.tasks.map(task => ({
  id: task.id, nl: task.title, en: CATALOG_EN[task.id].title,
  roomNL: group.label, roomEN: GROUPS_EN[group.id],
  minutes: task.minutes, effort: task.effort, room: task.room, period: task.time_of_day,
  interval: task.interval_days ?? 7, weekdays: task.weekdays,
})))
writeFileSync('LocalGame/Sources/Resources/Library.json', JSON.stringify(library, null, 2) + '\n')

import { nl, en } from '../src/lib/i18n'
const copy = Object.fromEntries(Object.keys(nl)
  .filter(key => /^(b\.|ch\.|level\.titles|room\.|snooze\.r\.|bas\.)/.test(key))
  .map(k => [k, [nl[k as keyof typeof nl], en[k as keyof typeof en]]]))
writeFileSync('LocalGame/Sources/Resources/Copy.json', JSON.stringify(copy, null, 2) + '\n')
