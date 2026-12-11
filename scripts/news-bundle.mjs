import { readFileSync, writeFileSync } from 'node:fs'

const devHeading = '# ggbandage (development version)'
const bulletStart = '- The bundle is built from '

const version = name =>
  JSON.parse(readFileSync(`node_modules/${name}/package.json`, 'utf8')).version

const bullet = `${bulletStart}\`@gmod/gfa-tabix\` ${version('@gmod/gfa-tabix')} and \`@jbrowse/bandage-core\` ${version('@jbrowse/bandage-core')}`

const news = readFileSync('NEWS.md', 'utf8')
const lines = news.startsWith(devHeading)
  ? news.split('\n')
  : [devHeading, '', ...news.split('\n')]

const sectionEnd = lines.findIndex((line, i) => i > 0 && line.startsWith('# '))
const end = sectionEnd === -1 ? lines.length : sectionEnd
const start = lines.findIndex(
  (line, i) => i < end && line.startsWith(bulletStart),
)
const bulletEnd =
  start === -1
    ? -1
    : lines.findIndex(
        (line, i) =>
          i > start && (line.startsWith('- ') || !line.startsWith('  ')),
      )

const contentEnd = lines.slice(0, end).findLastIndex(line => line !== '')

const updated =
  start === -1
    ? [
        ...lines.slice(0, contentEnd + 1),
        ...(contentEnd === 0 ? [''] : []),
        bullet,
        '',
        ...lines.slice(end),
      ]
    : [...lines.slice(0, start), bullet, ...lines.slice(bulletEnd)]

writeFileSync('NEWS.md', updated.join('\n'))
