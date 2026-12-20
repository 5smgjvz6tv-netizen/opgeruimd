import { CATALOG } from '../src/lib/catalog'
import { CATALOG_EN, GROUPS_EN } from '../src/lib/catalog.en'
import { writeFileSync } from 'node:fs'

const library = CATALOG.flatMap(group => group.tasks.map(task => ({
  id: task.id, nl: task.title, en: CATALOG_EN[task.id].title,
  roomNL: group.label, roomEN: GROUPS_EN[group.id],
  minutes: task.minutes, effort: task.effort,
  interval: task.interval_days ?? 7, weekdays: task.weekdays,
})))
writeFileSync('LocalGame/Sources/Resources/Library.json', JSON.stringify(library, null, 2) + '\n')
