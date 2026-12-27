// Offline only. Supply luau-web 1.5.1 via Node resolution or its entry path as argv[2].
import { readFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
const { LuauState } = await import(process.argv[2] ? pathToFileURL(process.argv[2]).href : 'luau-web')
const read = file => readFileSync(new URL(file, import.meta.url), 'utf8')
const script = read('../scripts/rts_mouse.luau')
const modules = ['rts_terrain', 'rts_infantry', 'rts_roster']
const vm = await LuauState.createAsync()
try {
  vm.loadstring(script, 'rts_mouse', true)
  const loaders = modules.map(name => {
    const source = read('../scripts/lib/' + name + '.luau')
    vm.loadstring(source, name, true)
    return `modules.${name} = (function()\n${source}\nend)()`
  })
  const harness = read('mock.luau')
    .replace('-- LIBRARIES', () => loaders.join('\n'))
    .replace('-- UNIT MOCK', () => read('actors.luau'))
    .replace('-- UNIT TESTS', () => read('roster.luau'))
    .replace('-- TERRAIN MOCK', () => read('world.luau'))
    .replace('-- SCRIPT UNDER TEST', () => script)
    .replace('-- TERRAIN TESTS', () => read('terrain.luau'))
  await vm.loadstring(harness, 'mouse_checks', true)()
} finally {
  vm.destroy()
}
